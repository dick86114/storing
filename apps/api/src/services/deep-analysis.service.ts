import { createHash } from 'node:crypto';
import { and, desc, eq, inArray, sql } from 'drizzle-orm';
import { asc } from 'drizzle-orm';
import { getArticleContent } from './reader.service.js';
import {
  buildDeepAnalysisPrompt,
  parseDeepAnalysisReport,
  renderDeepAnalysisMarkdown,
  type DeepAnalysisReport,
} from './deep-analysis-ai.service.js';
import { callUserAi } from './ai-provider.service.js';
import { resolveUserAiRuntimeConfig } from './user-ai-settings.service.js';
import { createDeepAnalysisNotification } from './user-notification.service.js';
import { workerDb as db } from '../db/index.js';
import { articleDeepAnalyses, articles } from '../db/schema.js';

export type DeepAnalysisStatus =
  | 'not_generated'
  | 'queued'
  | 'running'
  | 'succeeded'
  | 'failed';

export type DeepAnalysisSummary = {
  hasDeepAnalysis: boolean;
  status: DeepAnalysisStatus;
  version: number | null;
  generatedAt: Date | null;
  stale: boolean;
  errorCode: string | null;
  errorMessage: string | null;
};

export const DEEP_ANALYSIS_MAX_ATTEMPTS = 3;

const notGeneratedSummary: DeepAnalysisSummary = {
  hasDeepAnalysis: false,
  status: 'not_generated',
  version: null,
  generatedAt: null,
  stale: false,
  errorCode: null,
  errorMessage: null,
};

export async function ensureDeepAnalysisSchema(): Promise<void> {
  await db.execute(sql.raw(`
    CREATE TABLE IF NOT EXISTS article_deep_analyses (
      id SERIAL PRIMARY KEY,
      user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      article_id INTEGER NOT NULL REFERENCES articles(id) ON DELETE CASCADE,
      status TEXT NOT NULL DEFAULT 'queued',
      content_hash TEXT NOT NULL,
      report_json JSONB,
      report_markdown TEXT,
      provider_snapshot TEXT NOT NULL,
      model_snapshot TEXT NOT NULL,
      base_url_snapshot TEXT,
      prompt_tokens INTEGER,
      completion_tokens INTEGER,
      total_tokens INTEGER,
      content_truncated BOOLEAN NOT NULL DEFAULT FALSE,
      is_current BOOLEAN NOT NULL DEFAULT FALSE,
      version INTEGER NOT NULL DEFAULT 1,
      error_code TEXT,
      error_message TEXT,
      attempts INTEGER NOT NULL DEFAULT 0,
      duration_ms INTEGER,
      next_run_at TIMESTAMP,
      created_at TIMESTAMP NOT NULL DEFAULT NOW(),
      updated_at TIMESTAMP NOT NULL DEFAULT NOW(),
      started_at TIMESTAMP,
      finished_at TIMESTAMP
    )
  `));
  await db.execute(sql.raw(`
    ALTER TABLE article_deep_analyses ADD COLUMN IF NOT EXISTS provider_snapshot TEXT NOT NULL DEFAULT 'unknown'
  `));
  await db.execute(sql.raw(`
    ALTER TABLE article_deep_analyses ADD COLUMN IF NOT EXISTS duration_ms INTEGER
  `));
  await db.execute(sql.raw(`
    CREATE UNIQUE INDEX IF NOT EXISTS article_deep_analyses_user_article_active_idx
      ON article_deep_analyses(user_id, article_id)
      WHERE status IN ('queued', 'running')
  `));
  await db.execute(sql.raw(`
    CREATE INDEX IF NOT EXISTS article_deep_analyses_user_status_idx
      ON article_deep_analyses(user_id, status, created_at)
  `));
}

function normalizeSummary(row: typeof articleDeepAnalyses.$inferSelect): DeepAnalysisSummary {
  return {
    hasDeepAnalysis: row.status === 'succeeded',
    status: row.status as DeepAnalysisStatus,
    version: row.version,
    generatedAt: row.finishedAt,
    stale: row.status === 'succeeded' && !row.isCurrent,
    errorCode: row.errorCode,
    errorMessage: row.errorMessage,
  };
}

export async function getDeepAnalysisSummary(
  userId: number,
  articleId: number,
): Promise<DeepAnalysisSummary> {
  const [row] = await db
    .select()
    .from(articleDeepAnalyses)
    .where(and(
      eq(articleDeepAnalyses.userId, userId),
      eq(articleDeepAnalyses.articleId, articleId),
    ))
    .orderBy(desc(articleDeepAnalyses.createdAt))
    .limit(1);
  return row ? normalizeSummary(row) : notGeneratedSummary;
}

export async function attachDeepAnalysisSummaries(
  userId: number,
  articleIds: number[],
): Promise<Map<number, DeepAnalysisSummary>> {
  const uniqueIds = [...new Set(articleIds)]
    .filter((articleId) => Number.isInteger(articleId) && articleId > 0);
  const summaries = new Map<number, DeepAnalysisSummary>();
  if (uniqueIds.length === 0) return summaries;

  // 列表页只投影摘要所需字段：绝不能把历次版本几百 KB 的 report_json /
  // report_markdown 全量 JSONB 拉出来。
  const rows = await db
    .select({
      articleId: articleDeepAnalyses.articleId,
      status: articleDeepAnalyses.status,
      version: articleDeepAnalyses.version,
      finishedAt: articleDeepAnalyses.finishedAt,
      isCurrent: articleDeepAnalyses.isCurrent,
      errorCode: articleDeepAnalyses.errorCode,
      errorMessage: articleDeepAnalyses.errorMessage,
    })
    .from(articleDeepAnalyses)
    .where(and(
      eq(articleDeepAnalyses.userId, userId),
      inArray(articleDeepAnalyses.articleId, uniqueIds),
    ))
    .orderBy(desc(articleDeepAnalyses.createdAt));
  const latestByArticle = new Map<number, (typeof rows)[number]>();
  for (const row of rows) {
    if (!latestByArticle.has(row.articleId)) latestByArticle.set(row.articleId, row);
  }
  for (const articleId of uniqueIds) {
    const row = latestByArticle.get(articleId);
    summaries.set(articleId, row
      ? {
        hasDeepAnalysis: row.status === 'succeeded',
        status: row.status as DeepAnalysisStatus,
        version: row.version,
        generatedAt: row.finishedAt,
        stale: row.status === 'succeeded' && !row.isCurrent,
        errorCode: row.errorCode,
        errorMessage: row.errorMessage,
      }
      : notGeneratedSummary);
  }
  return summaries;
}

export function shouldRetryDeepAnalysisError(error: unknown): boolean {
  const message = error instanceof Error ? error.message : String(error);
  if (/^(AI_UNAUTHORIZED|AI_FORBIDDEN|AI_PAYMENT_REQUIRED|AI_MODEL_NOT_FOUND)(?::|$)/.test(message)) {
    return false;
  }
  return /AI_RATE_LIMITED|AI_PROVIDER_UNAVAILABLE|AI_NETWORK_FAILED|AI_TIMEOUT|\b429\b|\b5\d\d\b/.test(message);
}

function errorText(error: unknown): string {
  return error instanceof Error ? error.message : String(error);
}

function errorCodeFromError(error: unknown): string {
  return errorText(error).match(/^(AI_[A-Z0-9_]+)(?::|$)/)?.[1] ?? 'DEEP_ANALYSIS_FAILED';
}

export async function enqueueDeepAnalysis(
  userId: number,
  articleId: number,
): Promise<{ jobId: number; status: DeepAnalysisStatus }> {
  const startWorkers = () => {
    void runDeepAnalysisWorkers().catch((error) =>
      console.error('深度报告任务执行失败:', errorText(error)),
    );
  };
  // 结构由启动期版本化迁移保证；请求热路径绝不执行 DDL。
  const runtimeConfig = await resolveUserAiRuntimeConfig(userId);
  if (!runtimeConfig) {
    throw new Error('AI_NOT_CONFIGURED');
  }

  const [activeJob] = await db
    .select({ id: articleDeepAnalyses.id, status: articleDeepAnalyses.status })
    .from(articleDeepAnalyses)
    .where(and(
      eq(articleDeepAnalyses.userId, userId),
      eq(articleDeepAnalyses.articleId, articleId),
      sql`${articleDeepAnalyses.status} IN ('queued', 'running')`,
    ))
    .limit(1);
  if (activeJob) {
    startWorkers();
    return { jobId: activeJob.id, status: activeJob.status as DeepAnalysisStatus };
  }

  const [article] = await db
    .select({
      summary: articles.summary,
      contentMarkdown: articles.contentMarkdown,
      contentHtml: articles.contentHtml,
    })
    .from(articles)
    .where(eq(articles.id, articleId))
    .limit(1);
  if (!article) throw new Error('DEEP_ANALYSIS_ARTICLE_NOT_FOUND');

  const cachedMarkdown = await getArticleContent(articleId, 'markdown', 'desktop', userId).catch(() => null);
  // 已有 Markdown 时不再读取多 MB HTML。
  const cachedHtml = cachedMarkdown || article.contentMarkdown
    ? null
    : await getArticleContent(articleId, 'html', 'desktop', userId).catch(() => null);
  const content = cachedMarkdown || article.contentMarkdown || cachedHtml || article.contentHtml || article.summary || '';
  if (!content) throw new Error('DEEP_ANALYSIS_BODY_NOT_FOUND');
  const contentHash = createHash('sha256').update(content).digest('hex');
  const previousVersion = await db
    .select({ version: articleDeepAnalyses.version })
    .from(articleDeepAnalyses)
    .where(and(
      eq(articleDeepAnalyses.userId, userId),
      eq(articleDeepAnalyses.articleId, articleId),
    ))
    .orderBy(desc(articleDeepAnalyses.version))
    .limit(1);

  const [job] = await db.insert(articleDeepAnalyses).values({
    userId,
    articleId,
    status: 'queued',
    contentHash,
    providerSnapshot: runtimeConfig.provider,
    modelSnapshot: runtimeConfig.model,
    baseUrlSnapshot: runtimeConfig.baseUrl,
    version: (previousVersion[0]?.version ?? 0) + 1,
  }).returning({ id: articleDeepAnalyses.id });
  startWorkers();
  return { jobId: job.id, status: 'queued' };
}

async function claimNextDeepAnalysisJob() {
  const claimed = await db.transaction(async (database) => {
    const result = await database.execute(sql`
      SELECT *
      FROM article_deep_analyses
      WHERE status = 'queued'
        AND attempts < ${DEEP_ANALYSIS_MAX_ATTEMPTS}
        AND (next_run_at IS NULL OR next_run_at <= NOW())
        AND NOT EXISTS (
          SELECT 1
          FROM article_deep_analyses AS running
          WHERE running.user_id = article_deep_analyses.user_id
            AND running.status = 'running'
        )
      ORDER BY created_at
      FOR UPDATE SKIP LOCKED
      LIMIT 1
    `);
    const job = result.rows[0] as typeof articleDeepAnalyses.$inferSelect | undefined;
    if (!job) return null;
    const [claimed] = await database
      .update(articleDeepAnalyses)
      .set({
        status: 'running',
        attempts: job.attempts + 1,
        startedAt: new Date(),
        finishedAt: null,
        updatedAt: new Date(),
      })
      .where(eq(articleDeepAnalyses.id, job.id))
      .returning();
    return claimed;
  });
  return claimed;
}

async function buildArticleDeepInput(userId: number, articleId: number) {
  const [article] = await db
    .select({
      title: articles.title,
      summary: articles.summary,
      contentMarkdown: articles.contentMarkdown,
      contentHtml: articles.contentHtml,
    })
    .from(articles)
    .where(eq(articles.id, articleId))
    .limit(1);
  if (!article) throw new Error('DEEP_ANALYSIS_ARTICLE_NOT_FOUND');
  const cachedMarkdown = await getArticleContent(articleId, 'markdown', 'desktop', userId).catch(() => null);
  const cachedHtml = cachedMarkdown || article.contentMarkdown
    ? null
    : await getArticleContent(articleId, 'html', 'desktop', userId).catch(() => null);
  const content = cachedMarkdown || article.contentMarkdown || cachedHtml || article.contentHtml || article.summary || '';
  if (!content) throw new Error('DEEP_ANALYSIS_BODY_NOT_FOUND');
  return {
    title: article.title || '',
    summary: article.summary || '',
    content,
  };
}

async function completeDeepAnalysisJob(
  job: typeof articleDeepAnalyses.$inferSelect,
  report: DeepAnalysisReport,
  usage: {
    promptTokens: number | null;
    completionTokens: number | null;
    totalTokens: number | null;
  },
  contentTruncated: boolean,
) {
  await db.transaction(async (database) => {
    await database.update(articleDeepAnalyses)
      .set({ isCurrent: false })
      .where(and(
        eq(articleDeepAnalyses.userId, job.userId),
        eq(articleDeepAnalyses.articleId, job.articleId),
        eq(articleDeepAnalyses.isCurrent, true),
      ));
    await database.update(articleDeepAnalyses)
      .set({
        status: 'succeeded',
        reportJson: report,
        reportMarkdown: renderDeepAnalysisMarkdown(report),
        isCurrent: true,
        promptTokens: usage.promptTokens,
        completionTokens: usage.completionTokens,
        totalTokens: usage.totalTokens,
        durationMs: job.startedAt ? Date.now() - job.startedAt.getTime() : null,
        contentTruncated,
        errorCode: null,
        errorMessage: null,
        finishedAt: new Date(),
        updatedAt: new Date(),
      })
      .where(eq(articleDeepAnalyses.id, job.id));
  });
}

async function failDeepAnalysisJob(job: typeof articleDeepAnalyses.$inferSelect, error: unknown) {
  const errorCode = errorCodeFromError(error);
  const errorMessage = errorText(error).slice(0, 1000);
  const canRetry = shouldRetryDeepAnalysisError(error) && job.attempts < DEEP_ANALYSIS_MAX_ATTEMPTS;
  if (canRetry) {
    const retryDelayMs = Math.pow(2, job.attempts) * 1000;
    await db.update(articleDeepAnalyses).set({
      status: 'queued',
      errorCode,
      errorMessage,
      nextRunAt: new Date(Date.now() + retryDelayMs),
      finishedAt: null,
      updatedAt: new Date(),
    }).where(eq(articleDeepAnalyses.id, job.id));
    scheduleDeepAnalysisRetryWake(retryDelayMs);
    return;
  }
  await db.update(articleDeepAnalyses).set({
    status: 'failed',
    errorCode,
    errorMessage,
    nextRunAt: null,
    finishedAt: new Date(),
    updatedAt: new Date(),
  }).where(eq(articleDeepAnalyses.id, job.id));
}

export async function runDeepAnalysisWorkers(): Promise<void> {
  for (;;) {
    const job = await claimNextDeepAnalysisJob();
    if (!job) return;
    try {
      const runtimeConfig = await resolveUserAiRuntimeConfig(job.userId);
      if (!runtimeConfig) throw new Error('AI_NOT_CONFIGURED');
      const input = await buildArticleDeepInput(job.userId, job.articleId);
      const prompt = buildDeepAnalysisPrompt(input);
      let aiResult = await callUserAi(runtimeConfig, prompt.system, prompt.user, prompt.maxTokens, Number(process.env.AI_DEEP_ANALYSIS_TIMEOUT_MS || 150_000));
      let report: DeepAnalysisReport;
      try {
        report = parseDeepAnalysisReport(aiResult.content);
      } catch (error) {
        if (!errorText(error).startsWith('AI_OUTPUT_INVALID:')) throw error;
        const retryResult = await callUserAi(
          runtimeConfig,
          `${prompt.system} 上一次响应未通过 JSON 校验。本次必须只输出一个最小、完整、可直接 JSON.parse 的单行对象，严格使用规定数组数量的下限，不要任何额外字符。`,
          prompt.user,
          prompt.maxTokens,
          Number(process.env.AI_DEEP_ANALYSIS_TIMEOUT_MS || 150_000),
        );
        try {
          report = parseDeepAnalysisReport(retryResult.content);
        } catch (retryError) {
          throw new Error(`${errorText(retryError)}（已自动重试一次）`);
        }
        aiResult = {
          content: retryResult.content,
          promptTokens: sumTokenCount(aiResult.promptTokens, retryResult.promptTokens),
          completionTokens: sumTokenCount(aiResult.completionTokens, retryResult.completionTokens),
          totalTokens: sumTokenCount(aiResult.totalTokens, retryResult.totalTokens),
        };
      }
      await completeDeepAnalysisJob(job, report, {
        promptTokens: aiResult.promptTokens,
        completionTokens: aiResult.completionTokens,
        totalTokens: aiResult.totalTokens,
      }, prompt.contentTruncated);
      const [articleTitle] = await db
        .select({ title: articles.title })
        .from(articles)
        .where(eq(articles.id, job.articleId))
        .limit(1);
      await createDeepAnalysisNotification({
        userId: job.userId,
        articleId: job.articleId,
        articleTitle: articleTitle?.title ?? null,
        reportVersion: job.version,
      });
    } catch (error) {
      await failDeepAnalysisJob(job, error);
    }
  }
}

function sumTokenCount(left: number | null, right: number | null): number | null {
  if (left === null && right === null) return null;
  return (left ?? 0) + (right ?? 0);
}

const DEEP_ANALYSIS_STALE_MS = 10 * 60 * 1000;
let retryWakeTimer: NodeJS.Timeout | null = null;
let retryWakeAt = 0;
let sweepTimer: NodeJS.Timeout | null = null;

function wakeDeepAnalysisWorkers() {
  void runDeepAnalysisWorkers().catch((error) => console.error('深度报告任务执行失败:', errorText(error)));
}

/** 瞬态失败退避后主动唤醒 worker，避免 next_run_at 在未来时永久挂起。 */
export function scheduleDeepAnalysisRetryWake(delayMs: number) {
  if (!Number.isFinite(delayMs) || delayMs <= 0) return;
  const at = Date.now() + delayMs;
  if (retryWakeTimer && retryWakeAt <= at) return;
  if (retryWakeTimer) clearTimeout(retryWakeTimer);
  retryWakeAt = at;
  retryWakeTimer = setTimeout(() => {
    retryWakeTimer = null;
    retryWakeAt = 0;
    wakeDeepAnalysisWorkers();
  }, delayMs);
  retryWakeTimer.unref();
}

/**
 * 收割僵尸 running 任务：多实例/异常退出时，残留的 running 会让
 * `NOT EXISTS (status = 'running')` 永久阻塞该用户后续任务。
 */
export async function reapStaleDeepAnalysisJobs(): Promise<void> {
  await db.execute(sql`
    UPDATE article_deep_analyses
    SET status = CASE WHEN attempts >= ${DEEP_ANALYSIS_MAX_ATTEMPTS} THEN 'failed' ELSE 'queued' END,
        started_at = NULL,
        next_run_at = CASE WHEN attempts >= ${DEEP_ANALYSIS_MAX_ATTEMPTS} THEN NULL ELSE NOW() END,
        error_code = CASE WHEN attempts >= ${DEEP_ANALYSIS_MAX_ATTEMPTS} THEN 'DEEP_ANALYSIS_STALE' ELSE error_code END,
        error_message = CASE
          WHEN attempts >= ${DEEP_ANALYSIS_MAX_ATTEMPTS} THEN '深度报告任务超时，已自动终止'
          ELSE '深度报告任务中断，已重新排队'
        END,
        finished_at = CASE WHEN attempts >= ${DEEP_ANALYSIS_MAX_ATTEMPTS} THEN NOW() ELSE NULL END,
        updated_at = NOW()
    WHERE status = 'running'
      AND started_at < NOW() - ${sql.raw(`INTERVAL '${Math.round(DEEP_ANALYSIS_STALE_MS / 1000)} seconds'`)}
  `);
}

/** 30s 兜底巡检：收割僵尸任务并推进重试队列。 */
export function startDeepAnalysisScheduler() {
  if (sweepTimer) return;
  sweepTimer = setInterval(() => {
    void reapStaleDeepAnalysisJobs()
      .catch((error) => console.error('深度报告僵尸任务收割失败:', errorText(error)))
      .then(() => wakeDeepAnalysisWorkers());
  }, 30_000);
  sweepTimer.unref();
}

export function stopDeepAnalysisScheduler() {
  if (sweepTimer) {
    clearInterval(sweepTimer);
    sweepTimer = null;
  }
  if (retryWakeTimer) {
    clearTimeout(retryWakeTimer);
    retryWakeTimer = null;
    retryWakeAt = 0;
  }
}

export async function resumeDeepAnalysisJobs(): Promise<void> {
  await db.update(articleDeepAnalyses)
    .set({ status: 'queued', startedAt: null, updatedAt: new Date() })
    .where(eq(articleDeepAnalyses.status, 'running'));
  await reapStaleDeepAnalysisJobs().catch(() => undefined);
  await runDeepAnalysisWorkers();
}

export async function retryDeepAnalysisJob(userId: number, jobId: number): Promise<void> {
  const [job] = await db
    .select()
    .from(articleDeepAnalyses)
    .where(and(
      eq(articleDeepAnalyses.id, jobId),
      eq(articleDeepAnalyses.userId, userId),
    ))
    .limit(1);
  if (!job) throw new Error('DEEP_ANALYSIS_JOB_NOT_FOUND');
  if (job.status !== 'failed') throw new Error('DEEP_ANALYSIS_JOB_NOT_RETRYABLE');
  await db.update(articleDeepAnalyses).set({
    status: 'queued',
    attempts: 0,
    errorCode: null,
    errorMessage: null,
    nextRunAt: null,
    finishedAt: null,
    updatedAt: new Date(),
  }).where(eq(articleDeepAnalyses.id, job.id));
  void runDeepAnalysisWorkers().catch((error) => console.error('深度报告重试失败:', errorText(error)));
}

export function getDeepAnalysisVersions(userId: number, articleId: number) {
  return db
    .select({
      id: articleDeepAnalyses.id,
      version: articleDeepAnalyses.version,
      status: articleDeepAnalyses.status,
      isCurrent: articleDeepAnalyses.isCurrent,
      contentTruncated: articleDeepAnalyses.contentTruncated,
      totalTokens: articleDeepAnalyses.totalTokens,
      generatedAt: articleDeepAnalyses.finishedAt,
      createdAt: articleDeepAnalyses.createdAt,
    })
    .from(articleDeepAnalyses)
    .where(and(
      eq(articleDeepAnalyses.userId, userId),
      eq(articleDeepAnalyses.articleId, articleId),
    ))
    .orderBy(asc(articleDeepAnalyses.version));
}

export async function restoreDeepAnalysisVersion(
  userId: number,
  articleId: number,
  version: number,
): Promise<void> {
  await db.transaction(async (database) => {
    const [target] = await database
      .select({ id: articleDeepAnalyses.id })
      .from(articleDeepAnalyses)
      .where(and(
        eq(articleDeepAnalyses.userId, userId),
        eq(articleDeepAnalyses.articleId, articleId),
        eq(articleDeepAnalyses.version, version),
        eq(articleDeepAnalyses.status, 'succeeded'),
      ))
      .limit(1);
    if (!target) throw new Error('DEEP_ANALYSIS_VERSION_NOT_FOUND');
    await database.update(articleDeepAnalyses)
      .set({ isCurrent: false, updatedAt: new Date() })
      .where(and(
        eq(articleDeepAnalyses.userId, userId),
        eq(articleDeepAnalyses.articleId, articleId),
        eq(articleDeepAnalyses.isCurrent, true),
      ));
    await database.update(articleDeepAnalyses)
      .set({ isCurrent: true, updatedAt: new Date() })
      .where(eq(articleDeepAnalyses.id, target.id));
  });
}

export async function deleteDeepAnalysisForUser(
  userId: number,
  articleId: number,
): Promise<{ deletedVersions: number }> {
  const deleted = await db
    .delete(articleDeepAnalyses)
    .where(and(
      eq(articleDeepAnalyses.userId, userId),
      eq(articleDeepAnalyses.articleId, articleId),
    ))
    .returning({ id: articleDeepAnalyses.id });
  return { deletedVersions: deleted.length };
}
