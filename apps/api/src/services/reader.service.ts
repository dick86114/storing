import { db } from '../db/index.js';
import { articles, articleMetadata } from '../db/schema.js';
import { getAdminUserId } from './metadata-scope.service.js';
import { and, eq, sql } from 'drizzle-orm';
import { JSDOM } from 'jsdom';
import { assertSafeOutboundUrl } from './outbound-url-policy.service.js';
import { BoundedLruMap } from './lru-cache.js';
import { buildWeChatContentFromSnapshot } from './wechat-transcript.js';
import { describeCaptureError, type CaptureTrace } from './collect-capture-diagnostics.js';
import {
  extractTextFromHtml,
  extractPreferredCoverImage,
  type HtmlVariant,
  isSingleFileCaptureHtml,
  prepareCapturedDocument,
  runSingleFile,
  uploadImagesInCapturedDocument,
  validateCapturedHtml,
} from './singlefile.service.js';

// 文章抓取服务配置（从环境变量读取）
const READER_API_BASE = process.env.READER_API_BASE || 'https://weixin.ali.idickies.cc/api/public/v1/download';

// 图床服务配置（从环境变量读取）
const IMG_HOST = process.env.IMG_HOST || 'https://img.ali.idickies.cc';
const IMG_API_KEY = process.env.IMG_API_KEY || '';
/** 失败的展示元数据修复先冷却，避免每次翻页都重放同一批网络错误。 */
const DISPLAY_META_RETRY_DELAY_MS = 15 * 60 * 1000;
const displayMetaRetryAt = new BoundedLruMap<number, number>(10_000);
const COVER_IMAGE_RETRY_DELAY_MS = 15 * 60 * 1000;
const coverImageRetryAt = new BoundedLruMap<string, number>(10_000);

let ensureMobileHtmlColumnPromise: Promise<void> | null = null;
let ensureCoverVersionColumnPromise: Promise<void> | null = null;

/** Bump this when the server learns a higher-quality cover selection strategy. */
export const COVER_IMAGE_PROCESSING_VERSION = 3;

/** 微信转发导入正文渲染器版本；仅当落库版本低于此值时才重建正文。 */
export const WECHAT_RENDER_VERSION = 2;

export async function ensureWechatRenderVersionColumn() {
  await db.execute(sql.raw(`ALTER TABLE article_metadata ADD COLUMN IF NOT EXISTS wechat_render_version INTEGER NOT NULL DEFAULT 0`));
}

/** 内部导入不是网页，永远不能交给 HTTP 抓取或展示元数据修复。 */
export function isInternalWeChatImportUrl(url: string | null | undefined): boolean {
  return typeof url === 'string' && url.startsWith('qiankunjie://wechat-import/');
}

export async function ensureArticleMetadataCoverVersionColumn() {
  if (!ensureCoverVersionColumnPromise) {
    ensureCoverVersionColumnPromise = db
      .execute(sql.raw(`ALTER TABLE article_metadata ADD COLUMN IF NOT EXISTS cover_version INTEGER NOT NULL DEFAULT 0`))
      .then(() => undefined)
      .catch((error) => {
        ensureCoverVersionColumnPromise = null;
        throw error;
      });
  }

  await ensureCoverVersionColumnPromise;
}

export async function ensureArticleMetadataContentHtmlMobileColumn() {
  if (!ensureMobileHtmlColumnPromise) {
    ensureMobileHtmlColumnPromise = db
      .execute(sql.raw(`ALTER TABLE article_metadata ADD COLUMN IF NOT EXISTS content_html_mobile TEXT`))
      .then(() => undefined)
      .catch((error) => {
        ensureMobileHtmlColumnPromise = null;
        throw error;
      });
  }

  await ensureMobileHtmlColumnPromise;
}

/** 元信息页最大读取 5MB，防止恶意超大响应撑爆内存。 */
const DISPLAY_META_MAX_BYTES = 5 * 1024 * 1024;
/** 单张正文图片最大下载 20MB。 */
const IMAGE_DOWNLOAD_MAX_BYTES = 20 * 1024 * 1024;
/** 微信内嵌页 HTML 安全上限。 */
const WECHAT_EMBEDDED_MAX_BYTES = 5 * 1024 * 1024;

/**
 * 流式读取响应体并在超过上限时立即中断。Content-Length 可能缺失或被伪造，
 * 因此必须按真实字节数累加判断。
 */
async function readBodyWithLimit(res: Response, maxBytes: number): Promise<Uint8Array> {
  const declared = Number(res.headers.get('content-length') || '');
  if (Number.isFinite(declared) && declared > maxBytes) {
    await res.body?.cancel().catch(() => undefined);
    throw new Error(`响应体超过 ${Math.round(maxBytes / 1024 / 1024)}MB 限制`);
  }
  if (!res.body) return new Uint8Array(await res.arrayBuffer());

  const reader = res.body.getReader();
  const chunks: Uint8Array[] = [];
  let total = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    total += value.byteLength;
    if (total > maxBytes) {
      await reader.cancel().catch(() => undefined);
      throw new Error(`响应体超过 ${Math.round(maxBytes / 1024 / 1024)}MB 限制`);
    }
    chunks.push(value);
  }
  const merged = new Uint8Array(total);
  let offset = 0;
  for (const chunk of chunks) {
    merged.set(chunk, offset);
    offset += chunk.byteLength;
  }
  return merged;
}

async function readTextWithLimit(res: Response, maxBytes: number): Promise<string> {
  return new TextDecoder().decode(await readBodyWithLimit(res, maxBytes));
}

/**
 * 抓取 HTML 元信息：每一跳都经过 SSRF 校验，禁止自动跟随重定向。
 */
async function fetchHtmlWithSafeRedirects(originalUrl: string, timeoutMs: number): Promise<{ html: string; finalUrl: string }> {
  let currentUrl = await assertSafeOutboundUrl(originalUrl);
  for (let redirects = 0; redirects <= 5; redirects += 1) {
    await assertSafeOutboundUrl(currentUrl);
    const res = await fetch(currentUrl, {
      redirect: 'manual',
      headers: {
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
      },
      signal: AbortSignal.timeout(timeoutMs),
    });
    const location = res.headers.get('location');
    if (res.status >= 300 && res.status < 400) {
      await res.body?.cancel().catch(() => undefined);
      if (!location || redirects === 5) throw new Error('Display meta redirect invalid');
      currentUrl = new URL(location, currentUrl).toString();
      continue;
    }
    if (!res.ok) throw new Error(`Display meta fetch failed: ${res.status}`);
    return { html: await readTextWithLimit(res, DISPLAY_META_MAX_BYTES), finalUrl: currentUrl };
  }
  throw new Error('Display meta redirect too many');
}

/** 清洗 markdown：去掉 CSS 块、封面图、重复标题、微信导航文字等噪音 */
function cleanMarkdown(md: string): string {
  let result = md
    // 去掉 CSS 规则行（包含 { } 的行，如 #js_row... { ... }）
    .replace(/^[^{}\n]*\{[^}]*\}.*$/gm, '')
    // 去掉开头的封面图
    .replace(/^\s*!\[.*?\]\(.*?\)\s*\n?/m, '')
    // 去掉微信特有的导航文字
    .replace(/^.*在小说阅读器.*$/gm, '')
    .replace(/^.*去阅读.*$/gm, '')
    // 去掉 "原创 XXX XXX [XXX](...)" 行
    .replace(/^原创\s+\S+\s+\S+\s+\[.*?\]\(.*?\).*$/gm, '')
    // 去掉多余空行（连续 3 个以上换行变成 2 个）
    .replace(/\n{3,}/g, '\n\n')
    .trim();

  // 去掉开头的标题（Setext 标题 xxx\n=== 或 ATX 标题 # xxx），因为详情页已单独显示标题
  result = result
    .replace(/^.+\n={3,}\s*\n*/m, '')   // Setext: title\n===
    .replace(/^#{1,2}\s+.+\s*\n*/m, ''); // ATX: # title 或 ## title

  return result.trim();
}

/** 从 content_noencode 的 HTML 中提取正文和图片，按 <section> 分段处理 */
function extractContentFromHtml(html: string): { text: string; imageUrls: string[] } {
  const dom = new JSDOM(html);
  const doc = dom.window.document;

  const sections = doc.querySelectorAll('section');
  const imageUrls: string[] = [];
  const textParts: string[] = [];

  if (sections.length > 0) {
    // 按 <section> 标签分段
    for (const section of sections) {
      // 检测是否包含图片（<img> 或带 data-src 的图片）
      const imgs = section.querySelectorAll('img');
      if (imgs.length > 0) {
        for (const img of imgs) {
          const src = img.getAttribute('src') || img.getAttribute('data-src') || '';
          if (src && !src.startsWith('data:')) {
            imageUrls.push(src);
          }
        }
      } else {
        // 文本段落：提取纯文本，过滤掉空内容
        const text = section.textContent?.trim();
        if (text) {
          textParts.push(text);
        }
      }
    }
  } else {
    // 没有 section 标签，直接提取纯文本并按段落分割
    const body = doc.body;
    if (body) {
      // 按 p / div / br 分段
      const paragraphs = body.querySelectorAll('p, div');
      if (paragraphs.length > 0) {
        for (const p of paragraphs) {
          const text = p.textContent?.trim();
          if (text) {
            textParts.push(text);
          }
        }
      } else {
        // 兜底：取 body 纯文本
        const text = body.textContent?.trim();
        if (text) {
          textParts.push(text);
        }
      }

      // 提取所有图片
      const imgs = body.querySelectorAll('img');
      for (const img of imgs) {
        const src = img.getAttribute('src') || img.getAttribute('data-src') || '';
        if (src && !src.startsWith('data:')) {
          imageUrls.push(src);
        }
      }
    }
  }

  return {
    text: textParts.join('\n\n'),
    imageUrls,
  };
}

/** 检查 markdown 是否包含本地资源引用（如 ![[_resources/...]]） */
function hasLocalResourceRefs(md: string): boolean {
  return /!\[\[_resources\/.*?\]\]/.test(md);
}

/** 检查内容里是否还有会触发防盗链的微信图片外链 */
function hasWechatImageRefs(content: string): boolean {
  return /(mmbiz\.qpic\.cn|mmbiz\.qlogo\.cn|mmbiz\.qpic\.com|mp\.weixin\.qq\.com\/.*?(?:image|img))/i.test(content);
}

function getReadableTextLength(text: string): number {
  return text.replace(/\s+/g, '').length;
}

function hasUsefulMarkdownContent(md: string): boolean {
  const imageCount = [...md.matchAll(/!\[[^\]]*\]\(([^)]+)\)/g)].filter((match) => Boolean(match[1]?.trim())).length;
  const textOnly = md
    .replace(/!\[[^\]]*\]\([^)]+\)/g, '')
    .replace(/\[[^\]]+\]\([^)]+\)/g, '')
    .trim();

  return getReadableTextLength(textOnly) >= 80 || imageCount > 0;
}

function hasUsefulHtmlContent(html: string): boolean {
  const dom = new JSDOM(html);
  const doc = dom.window.document;

  doc.querySelectorAll('script, style, noscript, template').forEach((node) => node.remove());

  const bodyTextLength = getReadableTextLength(doc.body?.textContent || doc.documentElement.textContent || '');
  const imageCount = Array.from(doc.querySelectorAll('img')).filter((img) => Boolean(getImgOriginalUrl(img))).length;
  const hasEmptyWechatShareShell = Boolean(doc.querySelector('#js_article.share_content_page'))
    && getReadableTextLength(doc.querySelector('#js_base_container')?.textContent || '') === 0
    && imageCount === 0;

  return !hasEmptyWechatShareShell && (bodyTextLength >= 80 || imageCount > 0);
}

export function hasUsefulContent(content: string, format: 'markdown' | 'html'): boolean {
  return format === 'html' ? hasUsefulHtmlContent(content) : hasUsefulMarkdownContent(content);
}

/** 内部导入内容没有外部源，短聊天记录也不能套用网页抓取的“80 字有效正文”阈值。 */
function isInternalWeChatImport(originalUrl: string | null | undefined): boolean {
  return Boolean(originalUrl?.startsWith('qiankunjie://wechat-import/'));
}

function normalizeRawHtmlFragment(html: string): string {
  const hasBlockTags = /<\/?(?:article|section|p|div|h[1-6]|blockquote|ul|ol|li|figure|table|pre)\b/i.test(html);
  if (hasBlockTags) return html;

  return html
    .split(/\n{2,}/)
    .map((part) => part.trim())
    .filter(Boolean)
    .map((part) => `<p>${part.replace(/\n/g, '<br />')}</p>`)
    .join('\n');
}

/**
 * 保留微信 Reader 的原始内联样式。
 *
 * 微信正文会用 `font-size: 0`、`line-height: 0` 和 `margin: 0` 表示布局占位，
 * 代码块也依赖内联样式维持原文的背景、字号和空白处理。这里不能把 style
 * 属性整体删除；安全属性会在 API 响应出口由 sanitizeCapturedHtml 处理。
 */
export function normalizeWechatContentHtml(html: string): string {
  return html;
}

function normalizeImageUrl(url: string): string {
  const trimmed = url.trim().replace(/&amp;/g, '&');
  if (trimmed.startsWith('//')) return `https:${trimmed}`;
  return trimmed;
}

/**
 * The WeChat Reader JSON exposes the article's real public cover at `cdn_url`.
 * It is separate from `content_noencode` and `picture_page_info_list`, so the
 * first body image cannot reliably stand in for the official cover.
 */
export function extractWechatCoverImage(rawContent: unknown): string | null {
  if (!rawContent || typeof rawContent !== 'object' || Array.isArray(rawContent)) return null;
  const content = rawContent as Record<string, unknown>;
  const candidates = [
    content.cdn_url,
    content.cdn_url_235_1,
    content.cdn_url_16_9,
    content.cdn_url_1_1,
    content.cdn_url_3_4,
    content.wechatCoverImage,
  ];

  for (const candidate of candidates) {
    if (typeof candidate !== 'string') continue;
    const normalized = normalizeImageUrl(candidate);
    if (/^https?:\/\//i.test(normalized)) return normalized;
  }
  return null;
}

function isWechatArticleUrl(url: string | null | undefined): boolean {
  try {
    return new URL(url || '').hostname.endsWith('mp.weixin.qq.com');
  } catch {
    return false;
  }
}

function cleanText(value: string | null | undefined): string | null {
  const normalized = value?.replace(/\s+/g, ' ').trim();
  return normalized ? normalized : null;
}

type WechatEmbeddedPicture = {
  cdn_url: string;
  width?: number;
  height?: number;
  theme_color?: string;
};

type JavascriptStringResult = { value: string; end: number };

function readJavascriptString(source: string, quoteIndex: number): JavascriptStringResult | null {
  const quote = source[quoteIndex];
  if (quote !== "'" && quote !== '"') return null;

  let value = '';
  for (let index = quoteIndex + 1; index < source.length; index += 1) {
    const char = source[index];
    if (char === quote) return { value, end: index + 1 };
    if (char !== '\\') {
      value += char;
      continue;
    }

    const escaped = source[index + 1];
    if (escaped === undefined) break;
    index += 1;

    if (escaped === 'x') {
      const hex = source.slice(index + 1, index + 3);
      if (/^[0-9a-f]{2}$/i.test(hex)) {
        value += String.fromCharCode(Number.parseInt(hex, 16));
        index += 2;
        continue;
      }
    }
    if (escaped === 'u') {
      const hex = source.slice(index + 1, index + 5);
      if (/^[0-9a-f]{4}$/i.test(hex)) {
        value += String.fromCharCode(Number.parseInt(hex, 16));
        index += 4;
        continue;
      }
    }

    const simpleEscapes: Record<string, string> = {
      b: '\b',
      f: '\f',
      n: '\n',
      r: '\r',
      t: '\t',
      v: '\v',
      '0': '\0',
      '\\': '\\',
      "'": "'",
      '"': '"',
      '/': '/',
    };
    if (escaped === '\n' || escaped === '\r') continue;
    value += simpleEscapes[escaped] ?? escaped;
  }
  return null;
}

function findJavascriptStringProperty(source: string, propertyName: string): string | null {
  const escapedName = propertyName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const propertyPattern = new RegExp(`\\b${escapedName}\\s*:\\s*(['"])`, 'g');
  const match = propertyPattern.exec(source);
  if (!match) return null;
  const quoteIndex = match.index + match[0].length - 1;
  return readJavascriptString(source, quoteIndex)?.value ?? null;
}

function findBalancedArray(source: string, propertyName: string): string | null {
  const propertyIndex = source.indexOf(propertyName);
  if (propertyIndex < 0) return null;
  const start = source.indexOf('[', propertyIndex + propertyName.length);
  if (start < 0) return null;

  let depth = 0;
  let quote: string | null = null;
  let escaped = false;
  for (let index = start; index < source.length; index += 1) {
    const char = source[index];
    if (quote) {
      if (escaped) {
        escaped = false;
      } else if (char === '\\') {
        escaped = true;
      } else if (char === quote) {
        quote = null;
      }
      continue;
    }
    if (char === "'" || char === '"') {
      quote = char;
      continue;
    }
    if (char === '[') depth += 1;
    if (char === ']') {
      depth -= 1;
      if (depth === 0) return source.slice(start, index + 1);
    }
  }
  return null;
}

function splitTopLevelObjects(arraySource: string): string[] {
  const objects: string[] = [];
  let objectStart = -1;
  let braceDepth = 0;
  let quote: string | null = null;
  let escaped = false;

  for (let index = 0; index < arraySource.length; index += 1) {
    const char = arraySource[index];
    if (quote) {
      if (escaped) escaped = false;
      else if (char === '\\') escaped = true;
      else if (char === quote) quote = null;
      continue;
    }
    if (char === "'" || char === '"') {
      quote = char;
      continue;
    }
    if (char === '{') {
      if (braceDepth === 0) objectStart = index;
      braceDepth += 1;
    } else if (char === '}') {
      braceDepth -= 1;
      if (braceDepth === 0 && objectStart >= 0) {
        objects.push(arraySource.slice(objectStart, index + 1));
        objectStart = -1;
      }
    }
  }
  return objects;
}

function extractWechatEmbeddedPictures(source: string): WechatEmbeddedPicture[] {
  const arraySource = findBalancedArray(source, 'picture_page_info_list');
  if (!arraySource) return [];

  const pictures: WechatEmbeddedPicture[] = [];
  const seen = new Set<string>();
  for (const objectSource of splitTopLevelObjects(arraySource)) {
    const cdnUrl = findJavascriptStringProperty(objectSource, 'cdn_url');
    if (!cdnUrl) continue;
    const normalizedUrl = normalizeImageUrl(cdnUrl);
    if (seen.has(normalizedUrl)) continue;
    seen.add(normalizedUrl);

    const widthText = findJavascriptStringProperty(objectSource, 'width');
    const heightText = findJavascriptStringProperty(objectSource, 'height');
    const themeColor = findJavascriptStringProperty(objectSource, 'theme_color');
    const width = widthText ? Number(widthText) : undefined;
    const height = heightText ? Number(heightText) : undefined;
    pictures.push({
      cdn_url: normalizedUrl,
      ...(Number.isFinite(width) && width! > 0 ? { width } : {}),
      ...(Number.isFinite(height) && height! > 0 ? { height } : {}),
      ...(themeColor ? { theme_color: themeColor } : {}),
    });
  }
  return pictures;
}

/**
 * Parses WeChat's public-page bootstrap object without evaluating page JavaScript.
 * New picture-page posts often return 204 from the Reader JSON endpoint while the
 * complete content_noencode and ordered picture list remain embedded in cgiDataNew.
 */
export function extractWechatEmbeddedDataFromHtml(html: string): any | null {
  const marker = 'window.cgiDataNew';
  const markerIndex = html.indexOf(marker);
  if (markerIndex < 0) return null;
  const scriptEnd = html.indexOf('</script>', markerIndex);
  const source = html.slice(markerIndex, scriptEnd > markerIndex ? scriptEnd : undefined);

  const title = findJavascriptStringProperty(source, 'title');
  const nickName = findJavascriptStringProperty(source, 'nick_name');
  const description = findJavascriptStringProperty(source, 'desc');
  const contentNoencode = findJavascriptStringProperty(source, 'content_noencode') || description;
  const pictures = extractWechatEmbeddedPictures(source);
  if (!contentNoencode && pictures.length === 0) return null;

  return {
    base_resp: { ret: 0, errmsg: 'ok' },
    title: cleanText(title),
    nick_name: cleanText(nickName),
    content_noencode: contentNoencode || (title ? `<p>${title}</p>` : '<p>微信公众号图片文章</p>'),
    picture_page_info_list: pictures,
    collect_source: 'wechat_embedded_page',
  };
}

async function fetchWechatEmbeddedData(url: string, onStatus?: (status: number) => void): Promise<any | null> {
  const res = await fetch(url, {
    headers: {
      'User-Agent': 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
      'Accept-Language': 'zh-CN,zh;q=0.9',
      Accept: 'text/html,application/xhtml+xml',
    },
    redirect: 'follow',
    signal: AbortSignal.timeout(45000),
  });
  onStatus?.(res.status);
  if (!res.ok) throw new Error(`Wechat public page error: ${res.status}`);
  const html = await readTextWithLimit(res, WECHAT_EMBEDDED_MAX_BYTES);
  return extractWechatEmbeddedDataFromHtml(html);
}

function extractTitleFromDocument(doc: Document): string | null {
  return cleanText(
    doc.querySelector('meta[property="og:title"]')?.getAttribute('content')
    || doc.querySelector('meta[name="twitter:title"]')?.getAttribute('content')
    || doc.querySelector('title')?.textContent
    || doc.querySelector('h1')?.textContent
  );
}

function extractSourceFromDocument(doc: Document, originalUrl: string): string | null {
  const source = cleanText(
    doc.querySelector('#js_name')?.textContent
    || doc.querySelector('meta[property="og:site_name"]')?.getAttribute('content')
    || doc.querySelector('meta[name="application-name"]')?.getAttribute('content')
  );
  if (source) return source.slice(0, 80);

  try {
    return new URL(originalUrl).hostname.replace(/^www\./, '').slice(0, 80) || null;
  } catch {
    return null;
  }
}

function extractAuthorFromDocument(doc: Document): string | null {
  return cleanText(
    doc.querySelector('meta[property="og:article:author"]')?.getAttribute('content')
    || doc.querySelector('meta[name="author"]')?.getAttribute('content')
    || doc.querySelector('#meta_content .rich_media_meta_text')?.textContent
  )?.slice(0, 80) || null;
}

function parsePublishTime(value: string | null | undefined): Date | null {
  const text = cleanText(value);
  if (!text) return null;

  const hasExplicitTimezone = /(?:[zZ]|[+-]\d{2}:?\d{2}|(?:\s|^)(?:UTC|GMT))$/.test(text);
  if (hasExplicitTimezone) {
    const timestamp = Date.parse(text);
    if (!Number.isNaN(timestamp)) return new Date(timestamp);
  }

  const normalized = text
    .replace(/[/.]/g, '-')
    .replace(/年/g, '-')
    .replace(/月/g, '-')
    .replace(/日/g, '')
    .replace(/[Tt]/g, ' ')
    .trim();

  const match = normalized.match(/^(\d{4})-(\d{1,2})-(\d{1,2})(?:\s+(\d{1,2}):(\d{2})(?::(\d{2}))?)?$/);
  if (!match) return null;

  const [, year, month, day, hour = '00', minute = '00', second = '00'] = match;
  const paddedMonth = month.padStart(2, '0');
  const paddedDay = day.padStart(2, '0');
  const paddedHour = hour.padStart(2, '0');
  return new Date(`${year}-${paddedMonth}-${paddedDay}T${paddedHour}:${minute}:${second}Z`);
}

function extractPublishTimeFromJsonLd(html: string): Date | null {
  const pattern = /"datePublished"\s*:\s*"([^"]+)"/g;
  for (const match of html.matchAll(pattern)) {
    const parsed = parsePublishTime(match[1]);
    if (parsed) return parsed;
  }

  return null;
}

function extractPublishTimeFromText(text: string): Date | null {
  const normalized = text.replace(/\s+/g, ' ').trim();
  if (!normalized) return null;

  const patterns = [
    /\b(20\d{2}[-/.年]\d{1,2}[-/.月]\d{1,2}(?:日)?\s+\d{1,2}:\d{2}(?::\d{2})?)/g,
    /\b(20\d{2}[-/.年]\d{1,2}[-/.月]\d{1,2}(?:日)?)/g,
  ];

  for (const pattern of patterns) {
    for (const match of normalized.matchAll(pattern)) {
      const parsed = parsePublishTime(match[1]);
      if (parsed) return parsed;
    }
  }

  return null;
}

function extractPublishTimeFromMarkdown(markdown: string): Date | null {
  const lines = markdown
    .split('\n')
    .map((line) => line.trim())
    .filter(Boolean)
    .slice(0, 20);

  const focusedText = lines.join(' ');
  return extractPublishTimeFromText(focusedText);
}

function extractPublishTimeFromCachedHtml(html: string): Date | null {
  const dom = new JSDOM(html);
  const doc = dom.window.document;
  doc.querySelectorAll('script, style, noscript, template').forEach((node) => node.remove());
  const focusedText = (doc.body?.textContent || '').slice(0, 2000);
  return extractPublishTimeFromText(focusedText);
}

function extractPublishTimestampFromHtml(html: string): Date | null {
  const patterns = [
    /"publish_time"\s*:\s*(\d{10})/,
    /publish_time%22%3A(\d{10})/,
    /oriCreateTime\s*[=:]\s*['"]?(\d{10})/,
    /createTime\s*[=:]\s*['"]?(\d{10})/,
    /\bct\s*=\s*['"]?(\d{10})/,
  ];

  for (const pattern of patterns) {
    const match = html.match(pattern);
    const timestamp = Number(match?.[1]);
    if (Number.isFinite(timestamp) && timestamp > 0) {
      return new Date(timestamp * 1000);
    }
  }

  return null;
}

function extractPublishTimeFromDocument(doc: Document): Date | null {
  const candidates = [
    doc.querySelector('meta[property="article:published_time"]')?.getAttribute('content'),
    doc.querySelector('meta[property="og:article:published_time"]')?.getAttribute('content'),
    doc.querySelector('meta[name="publishdate"]')?.getAttribute('content'),
    doc.querySelector('time[datetime]')?.getAttribute('datetime'),
    doc.querySelector('#publish_time')?.textContent,
    doc.querySelector('em#publish_time')?.textContent,
  ];

  for (const candidate of candidates) {
    const parsed = parsePublishTime(candidate);
    if (parsed) return parsed;
  }

  return null;
}

function displayMetaFetchErrorMessage(error: unknown): string {
  const cause = (error as { cause?: { code?: string } })?.cause;
  const message = error instanceof Error ? error.message : String(error);
  return cause?.code ? `${message} (${cause.code})` : message;
}

function extractWechatDisplayMetaFromMarkdown(markdown: string) {
  const lines = markdown
    .split('\n')
    .map((line) => line.trim())
    .filter(Boolean);

  for (const line of lines) {
    if (!line.includes('[') || !line.includes('javascript:void')) continue;

    const sourceMatch = line.match(/\[([^\]]+)\]\(javascript:void\\?\(0\\?\);\)/);
    const source = cleanText(sourceMatch?.[1]);
    if (!source) continue;

    const authorPart = cleanText(line.replace(sourceMatch?.[0] || '', ''));
    const author = authorPart ? authorPart.split(/\s+/)[0] : null;
    return {
      source: source.slice(0, 80),
      author: author?.slice(0, 80) || null,
    };
  }

  return { source: null, author: null };
}

async function fetchArticleDisplayMeta(originalUrl: string): Promise<{
  title: string | null;
  source: string | null;
  author: string | null;
  publishTime: Date | null;
}> {
  const { html, finalUrl } = await fetchHtmlWithSafeRedirects(originalUrl, 15000);
  const dom = new JSDOM(html);
  const doc = dom.window.document;

  return {
    title: extractTitleFromDocument(doc),
    source: extractSourceFromDocument(doc, finalUrl),
    author: extractAuthorFromDocument(doc),
    publishTime:
      extractPublishTimeFromDocument(doc)
      || extractPublishTimeFromJsonLd(html)
      || extractPublishTimestampFromHtml(html)
      || extractPublishTimeFromText(doc.body?.textContent || ''),
  };
}

export async function repairArticleDisplayMeta(articleId: number, userId?: number): Promise<{
  title: string | null;
  source: string | null;
  author: string | null;
  publishTime: Date | null;
} | null> {
  const scopedUserId = userId ?? await getAdminUserId();
  const metadataScope = and(eq(articles.id, articleMetadata.articleId), eq(articleMetadata.userId, scopedUserId));
  const [article] = await db
    .select({
      id: articles.id,
      title: articles.title,
      author: articles.author,
      source: articles.source,
      publishTime: articles.publishTime,
      originalUrl: articles.originalUrl,
      content: articles.content,
      contentMarkdown: articleMetadata.contentMd,
      contentHtml: articleMetadata.contentHtml,
    })
    .from(articles)
    .leftJoin(articleMetadata, metadataScope)
    .where(eq(articles.id, articleId));

  if (!article) return null;
  // 微信聊天记录没有“发布时间”概念；已有标题和来源时即为元数据完整，
  // 不能因为发布时间为空而反复 fetch qiankunjie:// 内部地址。
  if (article.title && article.source && isInternalWeChatImportUrl(article.originalUrl)) {
    return {
      title: article.title,
      source: article.source,
      author: article.author,
      publishTime: article.publishTime,
    };
  }
  if (article.title && article.source && article.publishTime) {
    displayMetaRetryAt.delete(articleId);
    return {
      title: article.title,
      source: article.source,
      author: article.author,
      publishTime: article.publishTime,
    };
  }

  let fetchedMeta: Awaited<ReturnType<typeof fetchArticleDisplayMeta>> | null = null;
  if (article.originalUrl) {
    const now = Date.now();
    const retryAt = displayMetaRetryAt.get(articleId) ?? 0;
    if (now < retryAt) {
      fetchedMeta = null;
    } else {
      try {
        fetchedMeta = await fetchArticleDisplayMeta(article.originalUrl);
        displayMetaRetryAt.delete(articleId);
      } catch (error) {
        displayMetaRetryAt.set(articleId, now + DISPLAY_META_RETRY_DELAY_MS);
        console.error(
          `Display meta fetch failed for article ${articleId}:`,
          displayMetaFetchErrorMessage(error),
        );
      }
    }
  }

  const markdownMeta = article.contentMarkdown
    ? extractWechatDisplayMetaFromMarkdown(article.contentMarkdown)
    : { source: null, author: null };

  const fallbackRawSource = cleanText((article.content as any)?.source);
  // 微信转发的聊天记录没有"发布时间"概念：正文里的日期是聊天发生时间，
  // 不能当作发布时间填入，否则列表会显示成几个月前。
  const isWeChatChat = (article.content as { type?: string } | null)?.type === 'wechat_chat';
  const cachedPublishTime = isWeChatChat
    ? null
    : (article.contentMarkdown ? extractPublishTimeFromMarkdown(article.contentMarkdown) : null)
      || (article.contentHtml ? extractPublishTimeFromCachedHtml(article.contentHtml) : null);

  const nextTitle = article.title || fetchedMeta?.title || null;
  const nextSource = article.source || fetchedMeta?.source || markdownMeta.source || fallbackRawSource || null;
  const nextAuthor = article.author || fetchedMeta?.author || markdownMeta.author || null;
  const nextPublishTime = article.publishTime || fetchedMeta?.publishTime || cachedPublishTime || null;

  if (
    nextTitle === article.title
    && nextSource === article.source
    && nextAuthor === article.author
    && nextPublishTime?.getTime?.() === article.publishTime?.getTime?.()
  ) {
    return {
      title: article.title,
      source: article.source,
      author: article.author,
      publishTime: article.publishTime,
    };
  }

  await db
    .update(articles)
    .set({
      title: nextTitle ?? undefined,
      source: nextSource ?? undefined,
      author: nextAuthor ?? undefined,
      publishTime: nextPublishTime ?? undefined,
      updatedAt: new Date(),
    })
    .where(eq(articles.id, articleId));

  return {
    title: nextTitle,
    source: nextSource,
    author: nextAuthor,
    publishTime: nextPublishTime,
  };
}

function getRawContentPictures(rawContent: any): WechatEmbeddedPicture[] {
  if (!Array.isArray(rawContent?.picture_page_info_list)) return [];

  const pictures: WechatEmbeddedPicture[] = [];
  const seen = new Set<string>();
  for (const picture of rawContent.picture_page_info_list) {
    if (typeof picture?.cdn_url !== 'string' || !picture.cdn_url.trim()) continue;
    const cdnUrl = normalizeImageUrl(picture.cdn_url);
    if (seen.has(cdnUrl)) continue;
    seen.add(cdnUrl);
    const width = Number(picture.width);
    const height = Number(picture.height);
    pictures.push({
      cdn_url: cdnUrl,
      ...(Number.isFinite(width) && width > 0 ? { width } : {}),
      ...(Number.isFinite(height) && height > 0 ? { height } : {}),
      ...(typeof picture.theme_color === 'string' && picture.theme_color ? { theme_color: picture.theme_color } : {}),
    });
  }
  return pictures;
}

function getRawContentPictureUrls(rawContent: any): string[] {
  return getRawContentPictures(rawContent).map((picture) => picture.cdn_url);
}

export async function buildHtmlFromRawContent(rawContent: any): Promise<string | null> {
  if (!rawContent?.content_noencode) return null;

  const html = normalizeWechatContentHtml(normalizeRawHtmlFragment(rawContent.content_noencode));
  const pictures = getRawContentPictures(rawContent);
  const pictureUrls = pictures.map((picture) => picture.cdn_url);
  if (pictureUrls.length === 0) return uploadImagesInHtml(html);

  const dom = new JSDOM(html);
  const doc = dom.window.document;
  const usedPictureIndexes = new Set<number>();
  let insertedByReference = hydrateInlinePictureImages(doc, pictures, usedPictureIndexes) > 0;

  for (const link of Array.from(doc.querySelectorAll<HTMLAnchorElement>('a.wx_img_refer_link[data-seq]'))) {
    const seq = Number(link.getAttribute('data-seq'));
    const pictureIndex = Number.isFinite(seq) ? seq - 1 : -1;
    const pictureUrl = pictureUrls[pictureIndex];
    if (!pictureUrl || usedPictureIndexes.has(pictureIndex)) continue;

    usedPictureIndexes.add(pictureIndex);
    insertedByReference = true;

    const figure = doc.createElement('figure');
    figure.className = 'wechat-inline-image';

    const img = doc.createElement('img');
    img.setAttribute('src', pictureUrl);
    img.setAttribute('alt', link.getAttribute('data-refer') || `图${seq}`);
    img.setAttribute('loading', 'lazy');
    const picture = pictures[pictureIndex];
    if (picture?.width) img.setAttribute('width', String(picture.width));
    if (picture?.height) img.setAttribute('height', String(picture.height));
    figure.setAttribute('data-seq', String(seq));
    figure.appendChild(img);

    const paragraph = link.closest('p, section, div');
    if (paragraph?.parentNode) {
      paragraph.parentNode.insertBefore(figure, paragraph.nextSibling);
    } else {
      link.parentNode?.insertBefore(figure, link.nextSibling);
    }
  }

  if (!insertedByReference) {
    const gallery = doc.createElement('section');
    gallery.className = 'wechat-picture-article';
    gallery.setAttribute('aria-label', `原文图片，共 ${pictures.length} 张`);
    for (let index = 0; index < pictures.length; index += 1) {
      const picture = pictures[index];
      const figure = doc.createElement('figure');
      figure.className = 'wechat-picture-page';
      figure.setAttribute('data-seq', String(index + 1));
      if (picture.theme_color) figure.style.backgroundColor = picture.theme_color;

      const img = doc.createElement('img');
      img.setAttribute('src', picture.cdn_url);
      img.setAttribute('alt', `原文第 ${index + 1} 张图片`);
      img.setAttribute('loading', index < 2 ? 'eager' : 'lazy');
      if (picture.width) img.setAttribute('width', String(picture.width));
      if (picture.height) img.setAttribute('height', String(picture.height));
      figure.appendChild(img);
      gallery.appendChild(figure);
    }
    doc.body.appendChild(gallery);

    const style = doc.createElement('style');
    style.setAttribute('data-storing-wechat-picture-style', 'true');
    style.textContent = `
      .wechat-picture-article { display: grid; gap: 16px; width: min(100%, 667px); margin: 18px auto 0; }
      .wechat-picture-page { margin: 0; overflow: hidden; border-radius: 10px; }
      .wechat-picture-page img { display: block; width: 100%; max-width: 100%; height: auto; margin: 0 auto; }
    `;
    doc.body.appendChild(style);
  } else {
    for (let index = 0; index < pictureUrls.length; index += 1) {
      if (usedPictureIndexes.has(index)) continue;
      const figure = doc.createElement('figure');
      figure.className = 'wechat-inline-image';

      const img = doc.createElement('img');
      img.setAttribute('src', pictureUrls[index]);
      img.setAttribute('alt', `图${index + 1}`);
      img.setAttribute('loading', 'lazy');
      if (pictures[index]?.width) img.setAttribute('width', String(pictures[index].width));
      if (pictures[index]?.height) img.setAttribute('height', String(pictures[index].height));
      figure.setAttribute('data-seq', String(index + 1));
      figure.appendChild(img);
      doc.body.appendChild(figure);
    }
  }

  return uploadImagesInHtml(doc.body?.innerHTML || html);
}

/**
 * content_noencode 中常常已经保留了按原文顺序排列的 `img[data-src]`。
 * 先给这些内嵌图补上真实地址，避免后续误判为“没有内嵌图片”而追加整套图集。
 */
function hydrateInlinePictureImages(
  doc: Document,
  pictures: WechatEmbeddedPicture[],
  usedPictureIndexes: Set<number>
): number {
  if (pictures.length === 0) return 0;

  const pictureIndexByUrl = new Map<string, number>();
  pictures.forEach((picture, index) => {
    pictureIndexByUrl.set(normalizeImageUrl(picture.cdn_url), index);
  });

  let hydrated = 0;
  for (const image of Array.from(doc.querySelectorAll<HTMLImageElement>('img'))) {
    if (image.closest('.wechat-picture-article')) continue;
    const originalUrl = getImgOriginalUrl(image);
    if (!originalUrl || originalUrl.startsWith('data:')) continue;

    const pictureIndex = pictureIndexByUrl.get(normalizeImageUrl(originalUrl));
    if (pictureIndex === undefined || usedPictureIndexes.has(pictureIndex)) continue;

    const picture = pictures[pictureIndex];
    image.setAttribute('src', picture.cdn_url);
    if (!image.getAttribute('loading')) image.setAttribute('loading', 'lazy');
    if (picture.width && !image.getAttribute('width')) {
      image.setAttribute('width', String(picture.width));
    }
    if (picture.height && !image.getAttribute('height')) {
      image.setAttribute('height', String(picture.height));
    }
    usedPictureIndexes.add(pictureIndex);
    hydrated += 1;
  }
  return hydrated;
}

function getImgOriginalUrl(img: HTMLImageElement): string | null {
  const candidateAttrs = [
    'data-src',
    'data-original',
    'data-backsrc',
    'data-croporisrc',
    'data-actualsrc',
    'data-lazy-src',
    'data-url',
    'src',
  ];

  for (const attr of candidateAttrs) {
    const value = img.getAttribute(attr);
    if (value?.startsWith('data:image/')) {
      return value;
    }
    if (value && !value.startsWith('data:')) {
      return normalizeImageUrl(value);
    }
  }

  return null;
}

function getDataImageBlob(dataUrl: string): { blob: Blob; filename: string } | null {
  const match = dataUrl.match(/^data:(image\/[a-zA-Z0-9.+-]+);base64,(.+)$/);
  if (!match) return null;

  const [, mime, base64] = match;
  try {
    const buffer = Buffer.from(base64, 'base64');
    const extension = mime.split('/')[1]?.replace('jpeg', 'jpg') || 'jpg';
    return { blob: new Blob([buffer], { type: mime }), filename: `image.${extension}` };
  } catch {
    return null;
  }
}

/** 上传单张图片到图床，返回新 URL */
export async function uploadImage(imageUrl: string): Promise<string | null> {
  try {
    let blob: Blob;
    let filename = 'image.jpg';

    if (imageUrl.startsWith('data:image/')) {
      const dataImage = getDataImageBlob(imageUrl);
      if (!dataImage) return null;
      blob = dataImage.blob;
      filename = dataImage.filename;
    } else {
      // 下载图片
      await assertSafeOutboundUrl(imageUrl);
      const imgRes = await fetch(imageUrl, {
        headers: { 'User-Agent': 'StoringBot/1.0', 'Referer': 'https://mp.weixin.qq.com/' },
        signal: AbortSignal.timeout(15000),
      });
      if (!imgRes.ok) return null;

      const buffer = await readBodyWithLimit(imgRes, IMAGE_DOWNLOAD_MAX_BYTES);
      const type = imgRes.headers.get('content-type') || undefined;
      blob = new Blob([buffer as unknown as BlobPart], type ? { type } : undefined);
      const urlExt = imageUrl.split('?')[0]?.match(/\.(png|jpe?g|webp|gif|avif)$/i)?.[1];
      if (urlExt) filename = `image.${urlExt.toLowerCase().replace('jpeg', 'jpg')}`;
    }

    // 上传到图床
    const form = new FormData();
    form.append('file', blob, filename);

    const uploadRes = await fetch(`${IMG_HOST}/api/upload/private`, {
      method: 'POST',
      headers: { 'X-API-Key': IMG_API_KEY },
      body: form,
      signal: AbortSignal.timeout(30000),
    });

    if (!uploadRes.ok) return null;
    const json = await uploadRes.json() as { success?: boolean; data?: { url?: string } };
    if (!json?.success || !json.data?.url) return null;

    return `${IMG_HOST}${json.data.url}`;
  } catch (e) {
    console.error(`Image upload failed: ${imageUrl}`, (e as Error).message);
    return null;
  }
}

/** 并发限制执行器 */
async function limitConcurrency<T>(tasks: (() => Promise<T>)[], limit: number): Promise<T[]> {
  const results: T[] = [];
  const executing: Promise<void>[] = [];

  for (const task of tasks) {
    const promise = task().then(result => {
      results.push(result);
      executing.splice(executing.indexOf(promise), 1);
    });
    executing.push(promise);

    if (executing.length >= limit) {
      await Promise.race(executing);
    }
  }

  await Promise.all(executing);
  return results;
}

/** 批量上传 markdown 中的图片到图床并替换 URL（限制并发） */
async function uploadImagesInMarkdown(md: string): Promise<string> {
  const imagePattern = /!\[([^\]]*)\]\(([^)]+)\)/g;
  const matches = [...md.matchAll(imagePattern)];
  if (matches.length === 0) return md;

  // 使用并发限制（最多 3 个并发）
  const tasks = matches.map((match) => {
    const [fullMatch, alt, url] = match;
    return async () => {
      // 跳过已经是图床的 URL
      if (url.startsWith(IMG_HOST)) return { original: fullMatch, replacement: fullMatch };
      const newUrl = await uploadImage(url);
      if (!newUrl) return { original: fullMatch, replacement: fullMatch };
      return { original: fullMatch, replacement: `![${alt}](${newUrl})` };
    };
  });

  const results = await limitConcurrency(tasks, 3);

  let result = md;
  for (const { original, replacement } of results) {
    if (original !== replacement) {
      result = result.replace(original, replacement);
    }
  }
  return result;
}

/** 批量上传 HTML 中的图片到图床并替换 URL（优先处理 data-src，最终赋给 src，限制并发） */
export async function uploadImagesInHtml(html: string): Promise<string> {
  const dom = new JSDOM(html);
  const doc = dom.window.document;
  const imgs = Array.from(doc.querySelectorAll('img'));
  if (imgs.length === 0) return html;

  const tasks = imgs.map((img) => async () => {
    const originalUrl = getImgOriginalUrl(img);
    if (!originalUrl || originalUrl.startsWith(IMG_HOST)) return null;

    const newUrl = await uploadImage(originalUrl);
    const resolvedUrl = newUrl
      || (originalUrl.startsWith('data:') ? null : originalUrl);
    return resolvedUrl ? { img, newUrl: resolvedUrl } : null;
  });

  const results = await limitConcurrency(tasks, 3);

  for (const result of results) {
    if (!result) continue;
    const { img, newUrl } = result;
    img.setAttribute('src', newUrl);
    img.setAttribute('referrerpolicy', 'no-referrer');
    if (!img.getAttribute('loading')) img.setAttribute('loading', 'lazy');
    img.setAttribute('decoding', 'async');
    img.removeAttribute('srcset');
    img.removeAttribute('data-src');
    img.removeAttribute('data-original');
    img.removeAttribute('data-backsrc');
    img.removeAttribute('data-croporisrc');
    img.removeAttribute('data-actualsrc');
    img.removeAttribute('data-lazy-src');
    img.removeAttribute('data-url');
  }

  return doc.body?.innerHTML || html;
}

/** 清洗 HTML：移除标题、作者信息等头部元素 */
function cleanHtml(html: string): string {
  // 使用 JSDOM 解析 HTML
  const dom = new JSDOM(html);
  const doc = dom.window.document;

  // 移除标题 (h1.rich_media_title 或 #activity-name)
  const titleEl = doc.querySelector('#activity-name, .rich_media_title');
  if (titleEl) titleEl.remove();

  // 移除作者信息 (#meta_content 或 .rich_media_meta_list)
  const metaEl = doc.querySelector('#meta_content, .rich_media_meta_list');
  if (metaEl) metaEl.remove();

  // 移除其他常见的微信头部元素
  const selectorsToRemove = [
    '#js_a11y_op_title_modify',  // 标题修改提示
    '#js_profile_card',          // 作者卡片
    '.rich_media_tool',          // 工具栏
    '#js_content_toolbar',       // 内容工具栏
    '#js_bottom_area',           // 底部区域
  ];
  
  for (const selector of selectorsToRemove) {
    const el = doc.querySelector(selector);
    if (el) el.remove();
  }

  // 返回 body 的 innerHTML
  return doc.body?.innerHTML || html;
}

/**
 * 从 Reader API 抓取文章内容（含图片上传）
 * @param url 原始文章 URL
 * @param format 格式：markdown 或 html
 */
async function fetchContent(url: string, format: 'markdown' | 'html' = 'markdown', onStatus?: (status: number) => void): Promise<string> {
  const apiUrl = `${READER_API_BASE}?url=${encodeURIComponent(url)}&format=${format}`;
  const res = await fetch(apiUrl, {
    headers: { 'User-Agent': 'StoringBot/1.0' },
    signal: AbortSignal.timeout(30000),
  });
  onStatus?.(res.status);
  if (!res.ok) throw new Error(`Reader API error: ${res.status}`);
  const raw = await res.text();
  const content = isWechatArticleUrl(url) ? normalizeWechatContentHtml(raw) : raw;
  
  if (format === 'html') {
    // HTML 格式：清洗、上传图片并替换 URL
    const cleaned = cleanHtml(content);
    return uploadImagesInHtml(cleaned);
  } else {
    // Markdown 格式：清洗并上传图片
    const cleaned = cleanMarkdown(content);
    return uploadImagesInMarkdown(cleaned);
  }
}

/**
 * 用 json 格式调用 Reader API 抓取公众号结构化数据。
 * 对部分公众号文章，html/markdown 格式只返回空壳页，而 json 能拿到
 * content_noencode / picture_page_info_list / title / nick_name 等完整字段，
 * 是正文与图片的兜底数据源。
 */
export async function fetchWechatJson(url: string, trace?: CaptureTrace): Promise<any> {
  const apiUrl = `${READER_API_BASE}?url=${encodeURIComponent(url)}&format=json`;
  let readerError: Error | null = null;
  const startedAt = performance.now();
  let readerStatus: number | undefined;

  try {
    const res = await fetch(apiUrl, {
      headers: { 'User-Agent': 'StoringBot/1.0' },
      signal: AbortSignal.timeout(30000),
    });
    readerStatus = res.status;
    if (!res.ok && res.status !== 204) throw new Error(`Reader API json error: ${res.status}`);
    let outcome = '响应为空';
    if (res.status !== 204) {
      const responseText = await res.text();
      if (responseText.trim()) {
        const data = JSON.parse(responseText) as any;
        if (data?.base_resp?.ret === 0 && data?.content_noencode) {
          trace?.('Reader JSON', startedAt, `HTTP ${res.status}；已取得结构化正文`);
          return data;
        }
        const code = data?.base_resp?.ret;
        outcome = Number.isSafeInteger(code) && code !== 0 ? `Reader 返回业务码 ${code}` : '响应缺少结构化正文';
      }
    }
    trace?.('Reader JSON', startedAt, `HTTP ${res.status}；${outcome}`);
  } catch (error) {
    readerError = error instanceof Error ? error : new Error(String(error));
    const reason = describeCaptureError(readerError);
    trace?.('Reader JSON', startedAt, readerStatus && !reason.startsWith('HTTP ') ? `HTTP ${readerStatus}；${reason}` : reason);
  }

  const embeddedStartedAt = performance.now();
  let embeddedStatus: number | undefined;
  try {
    const embeddedData = await fetchWechatEmbeddedData(url, (status) => { embeddedStatus = status; });
    const hasBody = embeddedData?.content_noencode || embeddedData?.picture_page_info_list?.length;
    trace?.('微信页面内嵌数据', embeddedStartedAt, `HTTP ${embeddedStatus}；${hasBody ? '已提取正文或图片' : '未找到内嵌正文或图片'}`);
    if (hasBody) return embeddedData;
  } catch (error) {
    trace?.('微信页面内嵌数据', embeddedStartedAt, describeCaptureError(error));
    const embeddedError = error instanceof Error ? error.message : String(error);
    if (readerError) throw new Error(`${readerError.message}; embedded page fallback: ${embeddedError}`);
    throw error;
  }

  if (readerError) throw readerError;
  return null;
}


function isSingleFileCollectedArticle(article: {
  content: unknown;
  contentHtml?: string | null;
}) {
  const rawContent = article.content as any;
  return rawContent?.collectMethod === 'singlefile' || isSingleFileCaptureHtml(article.contentHtml);
}

async function fetchSingleFileCaptureContent(originalUrl: string, variant: HtmlVariant) {
  const { html } = await runSingleFile(originalUrl, variant);
  const validation = validateCapturedHtml(html, originalUrl);
  if (!validation.ok) {
    throw new Error(validation.reason);
  }

  const prepared = prepareCapturedDocument(html, originalUrl);
  return uploadImagesInCapturedDocument(prepared.html, originalUrl, uploadImage);
}

async function fetchSingleFileMarkdownContent(originalUrl: string) {
  const html = await fetchSingleFileCaptureContent(originalUrl, 'desktop');
  return html ? extractTextFromHtml(html) : null;
}

type ArticleContentSource = {
  originalUrl: string | null;
  content: unknown;
  contentMarkdown: string | null;
  contentHtml: string | null;
};

async function fetchArticleContentFromSourceData(
  article: ArticleContentSource,
  articleId: number,
  format: 'markdown' | 'html',
  htmlVariant: HtmlVariant,
  allowStoredContent: boolean,
  trace?: CaptureTrace,
): Promise<string | null> {
  let content: string | null = null;

  if (format === 'html' && article.originalUrl && isSingleFileCollectedArticle(article)) {
    try {
      const captured = await fetchSingleFileCaptureContent(article.originalUrl, htmlVariant);
      if (captured && hasUsefulContent(captured, format)) {
        content = captured;
      }
    } catch (e) {
      console.error(`SingleFile ${htmlVariant} capture failed for article ${articleId}:`, (e as Error).message);
    }
  }

  if (format === 'markdown' && article.originalUrl && isSingleFileCollectedArticle(article)) {
    try {
      const captured = await fetchSingleFileMarkdownContent(article.originalUrl);
      if (captured && hasUsefulContent(captured, format)) {
        content = captured;
      }
    } catch (e) {
      console.error(`SingleFile markdown capture failed for article ${articleId}:`, (e as Error).message);
    }
  }

  if (!content && article.originalUrl) {
    const startedAt = performance.now();
    const step = `Reader ${format === 'html' ? 'HTML' : 'Markdown'}`;
    let status: number | undefined;
    try {
      const fetched = await fetchContent(article.originalUrl, format, (value) => { status = value; });
      let outcome = fetched?.trim() ? '响应未通过通用正文校验' : '响应为空或清洗后为空';
      if (fetched && hasUsefulContent(fetched, format)) {
        if (format === 'markdown' && hasLocalResourceRefs(fetched)) {
          outcome = '正文包含本地资源引用';
        } else {
          content = fetched;
          outcome = '已取得候选正文';
        }
      }
      trace?.(step, startedAt, `HTTP ${status}；${outcome}`);
    } catch (e) {
      const reason = describeCaptureError(e);
      if (trace) trace(step, startedAt, status && !reason.startsWith('HTTP ') ? `HTTP ${status}；${reason}` : reason);
      else console.error(`Reader API fetch failed for article ${articleId}:`, (e as Error).message);
    }
  }

  if (!content && article.originalUrl && /mp\.weixin\.qq\.com/i.test(article.originalUrl)) {
    // 公众号文章：json > md/html > SingleFile 逐级兜底
    let rawContent = (article.content as any) || { collectMethod: 'reader' };

    // 1. 先尝试 json 格式（能拿到 content_noencode 完整数据）
    if (!rawContent.content_noencode) {
      try {
        const wechatJson = await fetchWechatJson(article.originalUrl, trace);
        if (wechatJson && wechatJson.content_noencode) {
          rawContent = {
            ...rawContent,
            content_noencode: wechatJson.content_noencode,
            picture_page_info_list: wechatJson.picture_page_info_list ?? rawContent.picture_page_info_list ?? [],
          };
        }
      } catch (e) {
        if (!trace) console.error(`Wechat json fallback failed for article ${articleId}:`, (e as Error).message);
      }
    }

    // 2. 用 content_noencode 提取正文（md/html 格式已在上面的 fetchContent 尝试过）
    if (format === 'html') {
      if (rawContent.content_noencode) {
        const htmlContent = await buildHtmlFromRawContent(rawContent);
        if (htmlContent && hasUsefulContent(htmlContent, format)) {
          content = htmlContent;
        }
      }
    } else {
      const parts: string[] = [];

      if (rawContent.content_noencode) {
        const extracted = extractContentFromHtml(normalizeWechatContentHtml(rawContent.content_noencode));
        if (extracted.text) {
          parts.push(extracted.text);
        }
        if (extracted.imageUrls.length > 0) {
          const uploadResults = await Promise.all(
            extracted.imageUrls.map(async (url) => {
              if (url.startsWith(IMG_HOST)) return `![图片](${url})`;
              const newUrl = await uploadImage(url);
              return newUrl ? `![图片](${newUrl})` : `![图片](${url})`;
            })
          );
          parts.push(...uploadResults);
        }
      }

      if (Array.isArray(rawContent.picture_page_info_list) && rawContent.picture_page_info_list.length > 0) {
        for (const pic of rawContent.picture_page_info_list) {
          if (pic.cdn_url) {
            const originalUrl = normalizeImageUrl(pic.cdn_url);
            const alreadyIncluded = parts.some(p => p.includes(originalUrl));
            if (!alreadyIncluded) {
              const newUrl = await uploadImage(originalUrl);
              parts.push(newUrl ? `![图片](${newUrl})` : `![图片](${originalUrl})`);
            }
          }
        }
      }

      if (parts.length > 0) {
        content = parts.join('\n\n');
      }
    }
  }

  // 3. 公众号文章：json/md/html 都失败时，最后尝试 SingleFile 抓取
  if (!content && article.originalUrl && /mp\.weixin\.qq\.com/i.test(article.originalUrl)) {
    const startedAt = performance.now();
    const step = `SingleFile ${format === 'html' ? 'HTML' : 'Markdown'} 回退`;
    try {
      const captured = format === 'html'
        ? await fetchSingleFileCaptureContent(article.originalUrl, htmlVariant)
        : await fetchSingleFileMarkdownContent(article.originalUrl);
      if (captured && hasUsefulContent(captured, format)) {
        content = captured;
      }
      trace?.(step, startedAt, content ? '已取得候选正文' : '未取得符合要求的正文');
    } catch (e) {
      if (trace) trace(step, startedAt, describeCaptureError(e));
      else console.error(`SingleFile fallback for WeChat article ${articleId} failed:`, (e as Error).message);
    }
  }


  if (!content && allowStoredContent) {
    const storedContent = format === 'html' ? article.contentHtml : article.contentMarkdown;
    if (storedContent && hasUsefulContent(storedContent, format)) {
      content = storedContent;
    }
  }

  return content;
}

/** 采集阶段在内存中验证远程正文，成功前不向共享文章表写入任何候选状态。 */
export async function fetchCapturedArticleContent(
  article: ArticleContentSource,
  format: 'markdown' | 'html',
  htmlVariant: HtmlVariant = 'desktop',
  trace?: CaptureTrace,
): Promise<string | null> {
  return fetchArticleContentFromSourceData(article, 0, format, htmlVariant, false, trace);
}

export async function fetchArticleContentFromSources(
  articleId: number,
  format: 'markdown' | 'html',
  htmlVariant: HtmlVariant = 'desktop'
): Promise<string | null> {
  const [article] = await db
    .select({
      originalUrl: articles.originalUrl,
      content: articles.content,
      contentMarkdown: articles.contentMarkdown,
      contentHtml: articles.contentHtml,
    })
    .from(articles)
    .where(eq(articles.id, articleId));

  if (!article) return null;
  return fetchArticleContentFromSourceData(article, articleId, format, htmlVariant, true);
}

async function saveArticleContentCache(
  articleId: number,
  format: 'markdown' | 'html',
  content: string,
  htmlVariant: HtmlVariant = 'desktop',
  userId?: number
): Promise<void> {
  const scopedUserId = userId ?? await getAdminUserId();
  const metadataScope = and(eq(articleMetadata.articleId, articleId), eq(articleMetadata.userId, scopedUserId));
  const [existing] = await db
    .select({ id: articleMetadata.id })
    .from(articleMetadata)
    .where(metadataScope);

  const updateField =
    format === 'html'
      ? htmlVariant === 'mobile'
        ? { contentHtmlMobile: content }
        : { contentHtml: content }
      : { contentMd: content };

  if (existing) {
    await db.update(articleMetadata)
      .set({ ...updateField, updatedAt: new Date() })
      .where(metadataScope);
  } else {
    await db.insert(articleMetadata)
      .values({ articleId, userId: scopedUserId, sourceType: 'system', ...updateField });
  }
}

async function markWechatRenderVersion(articleId: number, userId?: number): Promise<void> {
  const scopedUserId = userId ?? await getAdminUserId();
  await db
    .update(articleMetadata)
    .set({ wechatRenderVersion: WECHAT_RENDER_VERSION })
    .where(and(eq(articleMetadata.articleId, articleId), eq(articleMetadata.userId, scopedUserId)));
}

async function refreshArticleContentCache(
  articleId: number,
  format: 'markdown' | 'html',
  htmlVariant: HtmlVariant = 'desktop',
  userId?: number
): Promise<void> {
  const content = await fetchArticleContentFromSources(articleId, format, htmlVariant);
  if (content) {
    await saveArticleContentCache(articleId, format, content, htmlVariant, userId);
  }
}

/**
 * 获取文章内容（首次抓取并缓存，后续读库）
 * 优先从 Reader API 抓取，失败则 fallback 到 articles.content 字段
 * @param articleId 文章 ID
 * @param format 格式：markdown 或 html
 */
export async function getArticleContent(
  articleId: number,
  format: 'markdown' | 'html' = 'markdown',
  htmlVariant: HtmlVariant = 'desktop',
  userId?: number
): Promise<string | null> {
  const scopedUserId = userId ?? await getAdminUserId();
  const metadataScope = and(eq(articleMetadata.articleId, articleId), eq(articleMetadata.userId, scopedUserId));
  // 先查缓存
  // 单列 TOAST 投影：按请求格式只读取真正需要的那一列，避免把另外两列
  // 几 MB 的大字段也从磁盘/网络拖出来。
  const [meta] = await db
    .select({
      originalUrl: articles.originalUrl,
      contentMd: format === 'markdown' ? articleMetadata.contentMd : sql<string | null>`NULL`,
      contentHtml: format === 'html' && htmlVariant === 'desktop'
        ? articleMetadata.contentHtml
        : sql<string | null>`NULL`,
      contentHtmlMobile: format === 'html' && htmlVariant === 'mobile'
        ? articleMetadata.contentHtmlMobile
        : sql<string | null>`NULL`,
      wechatRenderVersion: articleMetadata.wechatRenderVersion,
    })
    .from(articleMetadata)
    .innerJoin(articles, eq(articles.id, articleMetadata.articleId))
    .where(metadataScope);
  const trustStoredContent = isInternalWeChatImport(meta?.originalUrl);

  if (format === 'html') {
    const cachedHtml = htmlVariant === 'mobile' ? meta?.contentHtmlMobile : meta?.contentHtml;

    // 内部导入按当前渲染器重建，旧版本缓存的纯文本正文也能升级为消息列表排版。
    // 版本一致且缓存可用时直接返回，避免每次读文都全量重建与字符串 diff。
    if (trustStoredContent) {
      if ((meta?.wechatRenderVersion ?? 0) >= WECHAT_RENDER_VERSION
        && cachedHtml
        && hasUsefulContent(cachedHtml, format)) {
        return cachedHtml;
      }
      const importedContent = await buildWeChatContentFromCache(articleId);
      if (importedContent?.html) {
        if (importedContent.html !== cachedHtml) {
          await saveArticleContentCache(articleId, 'html', importedContent.html, htmlVariant, userId);
        }
        await markWechatRenderVersion(articleId, userId);
        return importedContent.html;
      }
    }

    // HTML 格式：检查缓存
    if (cachedHtml && (trustStoredContent || hasUsefulContent(cachedHtml, format))) {
      // 旧版图片文章会额外追加整套图集，导致正文图片重复并全部集中到文末。
      // 首次读到这类缓存时同步重建一次，之后继续使用修正后的 HTML。
      if (!trustStoredContent && hasLegacyWechatPictureGallery(cachedHtml)) {
        const rebuilt = await fetchArticleContentFromSources(articleId, format, htmlVariant);
        if (rebuilt && hasUsefulContent(rebuilt, format) && !hasLegacyWechatPictureGallery(rebuilt)) {
          await saveArticleContentCache(articleId, format, rebuilt, htmlVariant, userId);
          return rebuilt;
        }
      }
      if (htmlVariant === 'desktop' && hasWechatImageRefs(cachedHtml)) {
        refreshArticleContentCache(articleId, format, htmlVariant, userId).catch((e) =>
          console.error(`Background HTML cache refresh failed for article ${articleId}:`, (e as Error).message)
        );
      }
      return cachedHtml;
    }

    if (cachedHtml) {
      const content = await fetchArticleContentFromSources(articleId, format, htmlVariant);
      if (!content) return null;
      await saveArticleContentCache(articleId, format, content, htmlVariant, userId)
      return content;
    }

    if (htmlVariant === 'mobile') {
      // 移动端缓存为空时才额外轻查一次桌面正文作为兜底。
      const [desktopFallback] = await db
        .select({ contentHtml: articleMetadata.contentHtml })
        .from(articleMetadata)
        .where(metadataScope);
      if (desktopFallback?.contentHtml && hasUsefulContent(desktopFallback.contentHtml, format)) {
        refreshArticleContentCache(articleId, format, htmlVariant, userId).catch((e) =>
          console.error(`Background mobile HTML cache refresh failed for article ${articleId}:`, (e as Error).message)
        );
        return desktopFallback.contentHtml;
      }
    }

    // 微信导入的聊天记录保存在本地，没有可抓取的外部源；
    // 存量文章缺 HTML 缓存时从 Markdown 现场生成并写回。
    const wechatContent = await buildWeChatContentFromCache(articleId);
    if (wechatContent?.html) {
      await saveArticleContentCache(articleId, 'html', wechatContent.html, htmlVariant, userId);
      return wechatContent.html;
    }
  } else {
    // Markdown 也从原始快照重建，避免历史脏缓存把阅读器 CSS 输出到导出文件。
    if (trustStoredContent) {
      if ((meta?.wechatRenderVersion ?? 0) >= WECHAT_RENDER_VERSION
        && meta?.contentMd
        && hasUsefulContent(meta.contentMd, format)) {
        return meta.contentMd;
      }
      const importedContent = await buildWeChatContentFromCache(articleId);
      if (importedContent?.markdown) {
        if (importedContent.markdown !== meta?.contentMd) {
          await saveArticleContentCache(articleId, 'markdown', importedContent.markdown, htmlVariant, userId);
        }
        await markWechatRenderVersion(articleId, userId);
        return importedContent.markdown;
      }
    }

    // Markdown 格式：检查缓存（排除本地资源引用的脏缓存）
    if (meta?.contentMd && (trustStoredContent || hasUsefulContent(meta.contentMd, format))) {
      if (!hasUsefulContent(meta.contentMd, format)) {
        return meta.contentMd;
      }
      if (hasLocalResourceRefs(meta.contentMd) || hasWechatImageRefs(meta.contentMd)) {
        refreshArticleContentCache(articleId, format, htmlVariant, userId).catch((e) =>
          console.error(`Background Markdown cache refresh failed for article ${articleId}:`, (e as Error).message)
        );
      }
      return meta.contentMd;
    }

    if (meta?.contentMd) {
      const content = await fetchArticleContentFromSources(articleId, format, htmlVariant);
      if (!content) return null;
      await saveArticleContentCache(articleId, format, content, htmlVariant, userId)
      return content;
    }
  }

  const content = await fetchArticleContentFromSources(articleId, format, htmlVariant);

  if (!content) return null;

  await saveArticleContentCache(articleId, format, content, htmlVariant, userId)

  return content;
}

function hasLegacyWechatPictureGallery(html: string): boolean {
  return html.includes('data-storing-wechat-picture-style="true"')
    && /<img\b[^>]*\bdata-src=/i.test(html);
}

/** 微信导入文章的存量兜底：用保存的原始聊天记录按最新排版重新渲染正文。 */
async function buildWeChatContentFromCache(
  articleId: number,
): Promise<{ markdown: string; html: string } | null> {
  const [article] = await db
    .select({ contentMeta: articles.content })
    .from(articles)
    .where(eq(articles.id, articleId));
  const content = article?.contentMeta as
    | { type?: string; transcript?: string | null; mediaFiles?: Array<{ name: string; url?: string | null; kind?: string }> }
    | null;
  if (content?.type !== 'wechat_chat' || !content.transcript) return null;

  return buildWeChatContentFromSnapshot({
    transcript: content.transcript,
    mediaFiles: content.mediaFiles,
  });
}

/** 从 markdown 中提取第一张图片 URL */
function extractFirstImageUrl(md: string): string | null {
  const match = md.match(/!\[.*?\]\(([^)]+)\)/);
  return match ? match[1] : null;
}

/** 从缓存正文 HTML 中选择首个普通正文图片，用于没有显式封面元素的旧文章。 */
export function extractFirstContentImageUrl(html: string, baseUrl?: string | null): string | null {
  return extractFirstContentImageUrlFromDocument(new JSDOM(html).window.document, baseUrl);
}

/** 复用已有 Document 的只读扫描版本，避免为封面选择重复解析同一份 HTML。 */
export function extractFirstContentImageUrlFromDocument(doc: Document, baseUrl?: string | null): string | null {
  const images = doc.querySelectorAll<HTMLImageElement>('#js_content img, article img, main img, figure img, img');
  for (const image of Array.from(images)) {
    const raw = getImgOriginalUrl(image);
    if (!raw || raw.startsWith('data:')) continue;
    try {
      const absolute = new URL(raw, baseUrl || undefined).toString();
      if (/^https?:\/\//i.test(absolute)) return absolute;
    } catch {
      const normalized = normalizeImageUrl(raw);
      if (/^https?:\/\//i.test(normalized)) return normalized;
    }
  }
  return null;
}

/**
 * 处理封面图：上传到图床，如果没有则从正文取第一张图
 * 保存到 article_metadata.cover_image
 */
export async function processCoverImage(articleId: number, userId?: number): Promise<string | null> {
  const scopedUserId = userId ?? await getAdminUserId();
  const metadataScope = and(eq(articleMetadata.articleId, articleId), eq(articleMetadata.userId, scopedUserId));
  const retryKey = `${scopedUserId}:${articleId}`;
  const retryAt = coverImageRetryAt.get(retryKey) ?? 0;
  if (retryAt > Date.now()) return null;
  if (retryAt) coverImageRetryAt.delete(retryKey);

  // 优先读取已缓存正文，避免为了确认“是否真的没有封面”再次发起远程抓取。
  const [article] = await db
    .select({
      coverImage: articles.coverImage,
      content: articles.content,
      originalUrl: articles.originalUrl,
      cachedHtml: articleMetadata.contentHtml,
      cachedMarkdown: articleMetadata.contentMd,
    })
    .from(articles)
    .leftJoin(articleMetadata, metadataScope)
    .where(eq(articles.id, articleId));

  if (!article) return null;

  let coverImageUrl: string | null = null;
  let contentResolved = Boolean(
    (article.cachedHtml && hasUsefulContent(article.cachedHtml, 'html'))
    || (article.cachedMarkdown && hasUsefulContent(article.cachedMarkdown, 'markdown'))
    || article.coverImage,
  );

  // WeChat's Reader JSON has a dedicated cdn_url for the public article cover.
  // It must win over the first body image in content_noencode/picture_page_info_list.
  let wechatCover = extractWechatCoverImage(article.content);
  let wechatLookupFailed = false;
  const originalUrl = article.originalUrl;
  if (!wechatCover && originalUrl && isWechatArticleUrl(originalUrl)) {
    const wechatJson = await fetchWechatJson(originalUrl).catch((error) => {
      console.error(`Wechat cover fetch failed for article ${articleId}:`, error instanceof Error ? error.message : error);
      wechatLookupFailed = true;
      return null;
    });
    wechatCover = extractWechatCoverImage(wechatJson);
    if (wechatCover) {
      contentResolved = true;
      const existingContent = article.content && typeof article.content === 'object' && !Array.isArray(article.content)
        ? article.content as Record<string, unknown>
        : {};
      await db.update(articles)
        .set({
          coverImage: wechatCover,
          content: { ...existingContent, wechatCoverImage: wechatCover },
          updatedAt: new Date(),
        })
        .where(eq(articles.id, articleId));
    }
  }

  // For ordinary web pages, select an explicit document cover before any fallback.
  let html = !wechatCover && article.cachedHtml && hasUsefulContent(article.cachedHtml, 'html')
    ? article.cachedHtml
    : null;
  if (!wechatCover && !html) {
    html = await getArticleContent(articleId, 'html', 'desktop', userId);
    if (html) contentResolved = true;
  }
  // 同一份 HTML 只解析一次：显式封面与正文首图共用只读 Document。
  const coverDoc = !wechatCover && html ? new JSDOM(html).window.document : null;
  const explicitCover = coverDoc && article.originalUrl
    ? extractPreferredCoverImage(coverDoc, article.originalUrl)
    : null;
  const bodyImageCover = !wechatCover && !explicitCover && coverDoc
    ? extractFirstContentImageUrlFromDocument(coverDoc, article.originalUrl)
    : null;

  if (wechatCover) {
    coverImageUrl = wechatCover;
  } else if (explicitCover) {
    coverImageUrl = explicitCover;
  } else if (bodyImageCover) {
    coverImageUrl = bodyImageCover;
  } else if (article.coverImage) {
    coverImageUrl = article.coverImage;
  } else {
    const markdown = article.cachedMarkdown && hasUsefulContent(article.cachedMarkdown, 'markdown')
      ? article.cachedMarkdown
      : await getArticleContent(articleId, 'markdown', 'desktop', userId);
    if (markdown) contentResolved = true;
    if (markdown) coverImageUrl = extractFirstImageUrl(markdown);
  }

  if (!coverImageUrl) {
    if (wechatLookupFailed || !contentResolved) {
      coverImageRetryAt.set(retryKey, Date.now() + COVER_IMAGE_RETRY_DELAY_MS);
      throw new Error('封面候选抓取失败，稍后再试');
    }
    // “没有可用封面”也是确定的处理结果；记录版本后列表无需在每次翻页时重复抓取。
    coverImageRetryAt.delete(retryKey);
    await db
      .update(articleMetadata)
      .set({ coverVersion: COVER_IMAGE_PROCESSING_VERSION, updatedAt: new Date() })
      .where(metadataScope);
    return null;
  }

  // 上传到图床；如果采集流程已经上传过，直接复用。
  const uploadedUrl = coverImageUrl.startsWith(IMG_HOST) ? coverImageUrl : await uploadImage(coverImageUrl);
  if (!uploadedUrl) {
    coverImageRetryAt.set(retryKey, Date.now() + COVER_IMAGE_RETRY_DELAY_MS);
    console.error(`Cover image upload failed for article ${articleId}: ${coverImageUrl}`);
    throw new Error('封面图上传失败，稍后再试');
  }
  coverImageRetryAt.delete(retryKey);

  // 确保当前用户 metadata 记录存在并保存封面图
  const [existingMeta] = await db
    .select({ id: articleMetadata.id })
    .from(articleMetadata)
    .where(metadataScope);

  if (existingMeta) {
    await db.update(articleMetadata)
      .set({ coverImage: uploadedUrl, coverVersion: COVER_IMAGE_PROCESSING_VERSION, updatedAt: new Date() })
      .where(metadataScope);
  } else {
    await db.insert(articleMetadata)
      .values({ articleId, userId: scopedUserId, sourceType: 'system', coverImage: uploadedUrl, coverVersion: COVER_IMAGE_PROCESSING_VERSION });
  }

  return uploadedUrl;
}
