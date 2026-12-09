import './env.js';
import { serve } from '@hono/node-server';
import { Hono } from 'hono';
import { compress } from 'hono/compress';
import { cors } from 'hono/cors';
import { logger } from 'hono/logger';
import { articlesRoutes } from './routes/articles.js';
import { searchRoutes } from './routes/search.js';
import { healthRoutes } from './routes/health.js';
import { authRoutes } from './routes/auth.js';
import { collectRoutes } from './routes/collect.js';
import { wechatRoutes } from './routes/wechat.js';
import { mcpRoutes } from './routes/mcp.js';
import { releasesRoutes } from './routes/releases.js';
import { categoriesRoutes } from './routes/categories.js';
import { initCollectSchema, resumePendingCollectJobs } from './services/collect.service.js';
import { ensureWeChatImportQueueSchema, resumeWeChatImportJobs } from './services/wechat-import-queue.service.js';
import { ensureArticleMetadataCoverVersionColumn, ensureWechatRenderVersionColumn } from './services/reader.service.js';
import { initMcpSchema, startMcpLogCleanupScheduler } from './services/mcp-auth.service.js';
import { ensureArchiveCategorySchema, ensurePrivateLibraryPublicationSchema, initArticleMetadataUserScope, repairCollectedArticleMetadataOwnership, repairMissingMcpSavedArticleMetadata } from './services/metadata-scope.service.js';
import { ensureConfiguredAdmin, initUserManagementSchema } from './services/admin-bootstrap.service.js';
import { initAdminAuditSchema } from './services/admin-audit.service.js';
import { initMobileSessionSchema } from './services/mobile-session.service.js';
import { dropRedundantDatabaseIndexes, ensureDatabaseIndexes } from './services/db-indexes.service.js';
import { ensureUserAiSettingsSchema } from './services/user-ai-settings.service.js';
import {
  ensureAiGenerationSchema,
  resumeAiGenerationJobs,
  startAiGenerationRetrySweeper,
  stopAiGenerationRetrySweeper,
} from './services/ai-generation.service.js';
import {
  ensureDeepAnalysisSchema,
  resumeDeepAnalysisJobs,
  startDeepAnalysisScheduler,
  stopDeepAnalysisScheduler,
} from './services/deep-analysis.service.js';
import { ensureUserNotificationSchema } from './services/user-notification.service.js';
import { cleanupExpiredBulkExportJobs, ensureBulkExportSchema, recoverInterruptedBulkExportJobs, startBulkExportCleanupScheduler, stopBulkExportCleanupScheduler } from './services/bulk-export-job.service.js';
import { aiRoutes } from './routes/ai.js';
import { deepAnalysisRoutes } from './routes/deep-analysis.js';
import { requireCsrfProtection } from './middleware/auth.js';
import { createAllowedCorsOrigins, resolveAllowedCorsOrigin } from './services/browser-extension-origin.service.js';
import { closeDbPools } from './db/index.js';
import { runVersionedMigrations } from './services/schema-migrations.service.js';

const app = new Hono();

app.use('*', logger());
app.use('*', compress());
app.use('*', requireCsrfProtection);

const allowedCorsOrigins = createAllowedCorsOrigins({
  appOrigin: process.env.APP_ORIGIN,
  browserExtensionOrigins: process.env.BROWSER_EXTENSION_ALLOWED_ORIGINS,
});

app.use('*', cors({
  origin: (origin) => resolveAllowedCorsOrigin(origin, allowedCorsOrigins),
  allowHeaders: ['Authorization', 'Content-Type', 'X-GitHub-Token'],
  allowMethods: ['GET', 'HEAD', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
  credentials: true,
}));

app.route('/api/v1', healthRoutes);
app.route('/api/v1', authRoutes);
app.route('/api/v1', articlesRoutes);
app.route('/api/v1', searchRoutes);
app.route('/api/v1', collectRoutes);
app.route('/api/v1', wechatRoutes);
app.route('/api/v1', mcpRoutes);
app.route('/api/v1', releasesRoutes);
app.route('/api/v1', categoriesRoutes);
app.route('/api/v1', aiRoutes);
app.route('/api/v1', deepAnalysisRoutes);

app.onError((err, c) => {
  console.error(err);
  return c.json({ error: { code: 'INTERNAL_ERROR', message: '服务器内部错误' } }, 500);
});

let mcpLogCleanupTimer: NodeJS.Timeout | null = null;
let httpServer: ReturnType<typeof serve> | null = null;
let shuttingDown = false;

// 启动服务
async function startServer() {
  // 所有结构迁移只执行一次；稳态启动仅读取版本表（~2ms），不再逐项跑 DDL。
  await runVersionedMigrations([
    { key: 'mcp-schema-v1', run: initMcpSchema },
    { key: 'user-management-v1', run: initUserManagementSchema },
    { key: 'admin-audit-v1', run: initAdminAuditSchema },
    { key: 'mobile-session-v1', run: initMobileSessionSchema },
    { key: 'user-ai-settings-v1', run: ensureUserAiSettingsSchema },
    { key: 'ai-generation-v1', run: ensureAiGenerationSchema },
    { key: 'deep-analysis-v1', run: ensureDeepAnalysisSchema },
    { key: 'user-notification-v1', run: ensureUserNotificationSchema },
    { key: 'bulk-export-v1', run: ensureBulkExportSchema },
  ]);
  const admin = await ensureConfiguredAdmin();
  console.log(admin.created ? `管理员账号已创建: ${admin.user.username}` : `管理员账号已就绪: ${admin.user.username}`);
  await runVersionedMigrations([
    { key: 'article-metadata-user-scope-v1', run: initArticleMetadataUserScope },
    { key: 'private-library-publication-v1', run: ensurePrivateLibraryPublicationSchema },
    { key: 'archive-category-v1', run: ensureArchiveCategorySchema },
    { key: 'collect-schema-v1', run: initCollectSchema },
    { key: 'wechat-import-queue-v1', run: ensureWeChatImportQueueSchema },
    { key: 'article-metadata-cover-version-v1', run: ensureArticleMetadataCoverVersionColumn },
    { key: 'article-metadata-wechat-render-version-v1', run: ensureWechatRenderVersionColumn },
    { key: 'repair-collected-ownership-v1', run: repairCollectedArticleMetadataOwnership },
    { key: 'repair-mcp-saved-metadata-v1', run: repairMissingMcpSavedArticleMetadata },
    { key: 'database-indexes-v1', run: ensureDatabaseIndexes },
    { key: 'database-redundant-index-drop-v1', run: dropRedundantDatabaseIndexes },
  ]);
  await resumePendingCollectJobs().catch((err) => console.error('恢复采集队列失败:', err));
  await resumeWeChatImportJobs().catch((err) => console.error('恢复微信导入队列失败:', err));
  await recoverInterruptedBulkExportJobs().catch((err) => console.error('恢复中断的批量导出任务失败:', err));
  await cleanupExpiredBulkExportJobs().catch((err) => console.error('清理过期批量导出任务失败:', err));
  mcpLogCleanupTimer = startMcpLogCleanupScheduler();
  startBulkExportCleanupScheduler();
  startAiGenerationRetrySweeper();
  startDeepAnalysisScheduler();

  httpServer = serve({ fetch: app.fetch, port: 1052 }, (info) => {
    console.log(`API server running on http://localhost:${info.port}`);
    // HTTP 端口就绪后再异步恢复队列。绝不在 serve() 之前等待外部 LLM 调用，
    // 否则一次模型服务抖动就会让健康检查失败并触发容器重启风暴。
    void resumeAiGenerationJobs().catch((err) => console.error('恢复 AI 生成任务失败:', err));
    void resumeDeepAnalysisJobs().catch((err) => console.error('恢复深度分析任务失败:', err));
  });
}

async function shutdown(signal: string) {
  if (shuttingDown) return;
  shuttingDown = true;
  console.log(`[api] received ${signal}, shutting down gracefully`);
  if (mcpLogCleanupTimer) clearInterval(mcpLogCleanupTimer);
  stopBulkExportCleanupScheduler();
  stopAiGenerationRetrySweeper();
  stopDeepAnalysisScheduler();
  const serverClosed = new Promise<void>((resolve) => {
    if (!httpServer) return resolve();
    try {
      (httpServer as unknown as { close: (cb?: () => void) => void }).close(() => resolve());
    } catch {
      resolve();
    }
  });
  const timeout = new Promise<void>((resolve) => setTimeout(resolve, 5000).unref());
  await Promise.race([serverClosed, timeout]);
  await closeDbPools().catch((err) => console.error('[api] 关闭数据库连接池失败:', err));
  process.exit(0);
}

process.on('SIGTERM', () => void shutdown('SIGTERM'));
process.on('SIGINT', () => void shutdown('SIGINT'));
process.on('unhandledRejection', (reason) => {
  console.error('[api] unhandled promise rejection:', reason);
});

startServer().catch((err) => {
  console.error('API 服务启动失败:', err);
  process.exit(1);
});
