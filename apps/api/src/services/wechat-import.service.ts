import { randomUUID } from 'node:crypto';
import { and, eq } from 'drizzle-orm';
import yauzl from 'yauzl';
import { workerDb as db } from '../db/index.js';
import { articleMetadata, articles } from '../db/schema.js';
import { allocateArticleIdInTransaction } from './article-id.service.js';
import { COVER_IMAGE_PROCESSING_VERSION } from './reader.service.js';
import {
  detectWeChatMediaKind,
  guessWeChatMime,
  parseWeChatIndividualTranscript,
  parseWeChatTranscript,
  renderWeChatPlainTextHtml,
  renderWeChatTranscriptMarkdown,
  renderWeChatTranscriptHtml,
  safeZipEntryName,
  WeChatMediaMap,
  WeChatMediaKind,
  WeChatTranscriptRecord,
} from './wechat-transcript.js';

/** 图床服务配置，与 reader.service 保持一致的部署变量。 */
const IMG_HOST = process.env.IMG_HOST || 'https://img.ali.idickies.cc';
const IMG_API_KEY = process.env.IMG_API_KEY || '';
/** 微信转发内容没有原网页封面，列表使用统一的乾坤戒插画。 */
const WECHAT_DEFAULT_COVER = 'https://img.ali.idickies.cc/i/4373e919-76c4-468a-b6e4-fc3c69f13562.webp';
const WECHAT_AUTHOR = '微信聊天记录';

/** 导入规模上限：微信单次合并转发不会超过这些量级，防止异常请求打爆内存。 */
export const WECHAT_IMPORT_MAX_FILE_COUNT = 32;
export const WECHAT_IMPORT_MAX_SINGLE_FILE_BYTES = 100 * 1024 * 1024;
export const WECHAT_IMPORT_MAX_TOTAL_BYTES = 300 * 1024 * 1024;
const MAX_TRANSCRIPT_BYTES = 16 * 1024 * 1024;
/** 图床上传并发，避免瞬时打满图床连接。 */
const UPLOAD_CONCURRENCY = 3;

export interface WeChatSharedFile {
  filename: string;
  mime: string;
  data: Buffer;
}

export interface WeChatImportOptions {
  userId: number;
  chatName?: string | null;
  source: 'android' | 'macos';
}

export interface WeChatImportResult {
  articleId: number;
  title: string;
  messageCount: number;
  mediaCount: number;
  uploadedMediaCount: number;
}

interface ZipEntryFile {
  name: string;
  data: Buffer;
}

export class WeChatImportError extends Error {
  constructor(
    message: string,
    readonly code: 'BAD_REQUEST' | 'UNSUPPORTED' = 'BAD_REQUEST',
  ) {
    super(message);
  }
}

/** 上传本地媒体二进制到图床。失败返回 null，由调用方降级记录，不阻塞入库。 */
async function uploadMediaToImgHost(file: { data: Buffer; filename: string; mime: string }): Promise<string | null> {
  if (!IMG_API_KEY) return null;
  try {
    const form = new FormData();
    form.append('file', new Blob([new Uint8Array(file.data)], { type: file.mime }), file.filename);
    const res = await fetch(`${IMG_HOST}/api/upload/private`, {
      method: 'POST',
      headers: { 'X-API-Key': IMG_API_KEY },
      body: form,
      signal: AbortSignal.timeout(60_000),
    });
    if (!res.ok) return null;
    const json = (await res.json()) as { success?: boolean; data?: { url?: string } };
    if (!json?.success || !json.data?.url) return null;
    return `${IMG_HOST}${json.data.url}`;
  } catch (error) {
    console.error(`WeChat media upload failed: ${file.filename}`, error instanceof Error ? error.message : String(error));
    return null;
  }
}

async function mapWithConcurrency<T, R>(items: T[], limit: number, fn: (item: T) => Promise<R>): Promise<R[]> {
  const results: R[] = new Array(items.length);
  let cursor = 0;
  const workers = Array.from({ length: Math.min(limit, items.length) }, async () => {
    while (cursor < items.length) {
      const index = cursor;
      cursor += 1;
      results[index] = await fn(items[index]);
    }
  });
  await Promise.all(workers);
  return results;
}

/** 从内存解析 ZIP：只保留普通文件，逐 entry 校验大小，杜绝 ZIP 炸弹。 */
function extractZipFiles(buffer: Buffer): Promise<ZipEntryFile[]> {
  return new Promise((resolve, reject) => {
    yauzl.fromBuffer(buffer, { lazyEntries: true, autoClose: true }, (error, zipFile) => {
      if (error || !zipFile) {
        reject(new WeChatImportError('微信导出的 ZIP 无法读取', 'UNSUPPORTED'));
        return;
      }
      const files: ZipEntryFile[] = [];
      let total = 0;
      // ZIP header 中的 uncompressedSize 可被伪造；另行统计真实解压字节数。
      let actualTotal = 0;
      let failed = false;
      const fail = (err: Error) => {
        if (failed) return;
        failed = true;
        try { zipFile.close(); } catch { /* 已关闭则忽略 */ }
        reject(err);
      };
      zipFile.on('error', fail);
      zipFile.on('entry', (entry: yauzl.Entry) => {
        const name = safeZipEntryName(entry.fileName);
        if (!name) {
          zipFile.readEntry();
          return;
        }
        if (entry.uncompressedSize > WECHAT_IMPORT_MAX_SINGLE_FILE_BYTES) {
          fail(new WeChatImportError(`ZIP 内文件过大：${name}`, 'BAD_REQUEST'));
          return;
        }
        total += entry.uncompressedSize;
        if (total > WECHAT_IMPORT_MAX_TOTAL_BYTES) {
          fail(new WeChatImportError('ZIP 解压总量超过限制', 'BAD_REQUEST'));
          return;
        }
        zipFile.openReadStream(entry, (streamError, readStream) => {
          if (streamError || !readStream) {
            fail(new WeChatImportError(`读取 ZIP 内文件失败：${name}`, 'UNSUPPORTED'));
            return;
          }
          const chunks: Buffer[] = [];
          let actualBytes = 0;
          readStream.on('data', (chunk: Buffer) => {
            actualBytes += chunk.length;
            actualTotal += chunk.length;
            if (actualBytes > WECHAT_IMPORT_MAX_SINGLE_FILE_BYTES) {
              readStream.destroy(new WeChatImportError(`ZIP 内文件解压后超过限制：${name}`, 'BAD_REQUEST'));
              return;
            }
            if (actualTotal > WECHAT_IMPORT_MAX_TOTAL_BYTES) {
              readStream.destroy(new WeChatImportError('ZIP 解压总量超过限制', 'BAD_REQUEST'));
              return;
            }
            chunks.push(chunk);
          });
          readStream.on('error', (streamError) => {
            fail(streamError instanceof WeChatImportError
              ? streamError
              : new WeChatImportError(`读取 ZIP 内文件失败：${name}`, 'UNSUPPORTED'));
          });
          readStream.on('end', () => {
            if (failed) return;
            files.push({ name, data: Buffer.concat(chunks) });
            zipFile.readEntry();
          });
        });
      });
      zipFile.on('end', () => {
        if (!failed) resolve(files);
      });
      zipFile.readEntry();
    });
  });
}

function formatDateTime(date: Date): string {
  const pad = (value: number) => String(value).padStart(2, '0');
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())} ${pad(date.getHours())}:${pad(date.getMinutes())}`;
}

/**
 * 统一处理从微信转发进来的文件：
 * macOS 合并转发的 ZIP 在服务端解开；安卓分享的散文件直接作为媒体处理。
 * 媒体一律先上图床，聊天记录与附件清单再入库并触发 AI 摘要。
 */
export async function importWeChatShare(files: WeChatSharedFile[], options: WeChatImportOptions): Promise<WeChatImportResult> {
  if (files.length === 0) throw new WeChatImportError('没有收到可导入的文件');
  if (files.length > WECHAT_IMPORT_MAX_FILE_COUNT) {
    throw new WeChatImportError(`单次最多导入 ${WECHAT_IMPORT_MAX_FILE_COUNT} 个文件`);
  }
  const totalBytes = files.reduce((sum, file) => sum + file.data.length, 0);
  if (totalBytes > WECHAT_IMPORT_MAX_TOTAL_BYTES) throw new WeChatImportError('导入内容总量超过限制');
  if (files.some((file) => file.data.length > WECHAT_IMPORT_MAX_SINGLE_FILE_BYTES)) {
    throw new WeChatImportError('单个文件超过 100MB 限制');
  }

  // 归一化文件名，避免客户端传来路径或空名。
  const normalized = files.map((file, index) => {
    const base = file.filename.split(/[\\/]/).pop() || `file-${index + 1}`;
    return { ...file, filename: base };
  });

  let transcriptText: string | null = null;
  let mediaFiles: Array<{ name: string; mime: string; data: Buffer }>;

  const zipInput = normalized.find((file) => file.data.length > 4 && file.data[0] === 0x50 && file.data[1] === 0x4b);
  if (zipInput) {
    const entries = await extractZipFiles(zipInput.data);
    const transcriptEntry =
      entries.find((entry) => entry.name === '聊天记录.txt') ??
      entries.find((entry) => entry.name.toLowerCase().endsWith('.txt') && entry.data.length <= MAX_TRANSCRIPT_BYTES);
    transcriptText = transcriptEntry ? transcriptEntry.data.toString('utf8') : null;
    mediaFiles = entries
      .filter((entry) => entry !== transcriptEntry)
      .map((entry) => ({ name: entry.name, mime: guessWeChatMime(entry.name, ''), data: entry.data }));
    // ZIP 外如果还带了散文件（分批转发场景），一并当作媒体。
    mediaFiles.push(
      ...normalized
        .filter((file) => file !== zipInput)
        .map((file) => ({ name: file.filename, mime: guessWeChatMime(file.filename, file.mime), data: file.data })),
    );
  } else {
    mediaFiles = normalized.map((file) => ({ name: file.filename, mime: guessWeChatMime(file.filename, file.mime), data: file.data }));
  }

  const uploadedUrls = await mapWithConcurrency(mediaFiles, UPLOAD_CONCURRENCY, async (file) => ({
    ...file,
    kind: detectWeChatMediaKind(file.name),
    url: await uploadMediaToImgHost({ data: file.data, filename: file.name, mime: file.mime }),
  }));
  const mediaMap: WeChatMediaMap = new Map(
    uploadedUrls.map((file) => [file.name, { url: file.url, kind: file.kind as WeChatMediaKind }]),
  );

  const standardRecords = transcriptText ? parseWeChatTranscript(transcriptText) : [];
  // 逐条转发没有「发送人/时间」头部，但保留「·消息」边界，可以按本地消息列表渲染。
  const records = standardRecords.length
    ? standardRecords
    : transcriptText
    ? parseWeChatIndividualTranscript(transcriptText)
    : [];
  const firstDate = records.find((record) => record.date)?.date ?? new Date();
  // 既不是合并聊天记录，也不是逐条消息列表时，保留原文作为文本笔记。
  const isPlainText = Boolean(transcriptText) && records.length === 0;
  const title = isPlainText
    ? `微信转发文本 ${formatDateTime(new Date())}`
    : standardRecords.length === 0 && records.length > 0
    ? `微信逐条转发 ${formatDateTime(firstDate)}`
    : options.chatName?.trim()
    ? `微信聊天记录：${options.chatName.trim()}`
    : `微信转发内容 ${formatDateTime(firstDate)}`;
  const markdown = isPlainText
    ? transcriptText ?? ''
    : transcriptText || uploadedUrls.length > 0
    ? renderWeChatTranscriptMarkdown({ records, mediaMap })
    : '';
  if (!markdown) throw new WeChatImportError('没有识别到聊天记录或媒体文件', 'UNSUPPORTED');
  // 阅读器默认请求 HTML 正文；微信导入没有可抓取的外部源，落库时直接生成。
  const html = isPlainText
    ? renderWeChatPlainTextHtml(transcriptText ?? '')
    : renderWeChatTranscriptHtml({ records, mediaMap });
  // 有正文图片：封面交给封面处理器取第一张图；
  // 纯文字记录：使用乾坤戒插画作为列表封面。
  const hasInlineImage = uploadedUrls.some(
    (file) => file.kind === 'image' && file.url && records.some((record) => record.text.includes(file.name)),
  );
  const coverImage = hasInlineImage ? null : WECHAT_DEFAULT_COVER;

  const now = new Date();
  // 客户端上传重试共用同一批次：originalUrl 以批次 ID 稳定，重复导入时改为更新而非新条目。
  const originalUrl = `qiankunjie://wechat-import/${randomUUID()}`;
  const articleValues = {
    title,
    author: WECHAT_AUTHOR,
    source: '微信',
    originalUrl,
    contentMarkdown: markdown,
    contentHtml: html,
    coverImage,
    content: {
      type: 'wechat_chat',
      platform: options.source,
      chatName: options.chatName?.trim() || null,
      messageCount: records.length,
      transcript: transcriptText,
      mediaFiles: uploadedUrls.map((file) => ({
        name: file.name,
        kind: file.kind,
        mime: file.mime,
        size: file.data.length,
        url: file.url,
      })),
    },
    readStatus: 'unread',
    createdAt: now,
    updatedAt: now,
  };
  const metadataValues = {
    userId: options.userId,
    sourceType: `wechat_${options.source}`,
    contentMd: markdown,
    contentHtml: html,
    coverImage,
    coverVersion: hasInlineImage ? 0 : COVER_IMAGE_PROCESSING_VERSION,
    isFavorited: false,
    isArchived: false,
    createdAt: now,
    updatedAt: now,
  };
  let articleId = 0;
  await db.transaction(async (tx) => {
    articleId = await allocateArticleIdInTransaction(tx);
    await tx.insert(articles).values({ id: articleId, ...articleValues });
    await tx.insert(articleMetadata).values({ articleId, ...metadataValues });
  });

  return {
    articleId,
    title,
    messageCount: records.length,
    mediaCount: mediaFiles.length,
    uploadedMediaCount: uploadedUrls.filter((file) => file.url).length,
  };
}
