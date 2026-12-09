'use client';

import { useCallback, useEffect, useMemo, useRef, useState, type CSSProperties, type MouseEvent as ReactMouseEvent, type PointerEvent as ReactPointerEvent, type RefObject } from 'react';
import { createPortal } from 'react-dom';
import NextImage from 'next/image';
import { useSWRConfig } from 'swr';
import QRCode from 'qrcode';
import { LeftOutlined, MoreOutlined, HeartOutlined, HeartFilled, FolderOutlined, FolderFilled, ShareAltOutlined, ReloadOutlined, RobotOutlined, CopyOutlined, ExportOutlined, GlobalOutlined, DeleteOutlined, UpOutlined, DownOutlined, ClockCircleOutlined, LoadingOutlined, ExclamationCircleOutlined, InfoCircleOutlined, CloseOutlined, BulbOutlined } from '@ant-design/icons';
import { useArticle, useArticleMeta } from '@/hooks/useArticle';
import { isCountsKey } from '@/hooks/useCounts';
import { getArticleContentCacheKey, deleteCachedArticleContent } from '@/lib/articleContentCache';
import { useToast } from '@/components/ui/Toast';
import { useAuth } from '@/components/providers/AuthContext';
import { DateText } from '@/lib/formatDate';
import { api, type ArticleHtmlVariant } from '@/lib/api';
import { assignmentFailure, type CategoryAssignmentOutcome } from '@/lib/category-picker';
import { stripExecutableContent, sanitizeArticleHtml } from '@/lib/articleHtml';
import { useBookmark } from '@/hooks/useBookmark';
import { BookmarkButton } from '@/components/ui/BookmarkButton';
import { useTheme, type ColorScheme } from '@/components/providers/ThemeProvider';
import { getArticleSourceIcon, getArticleSourceText } from '@/components/article/articleSourceIcon';
import type { ArticleListMutation } from '@/components/providers/ArticleContext';
import { CategoryPicker } from '@/components/category/CategoryPicker';
import { useCategoryCatalog, useRefreshCategoryCatalog } from '@/hooks/useCategoryCatalog';
import { useCategoryRecents } from '@/hooks/useCategoryRecents';
import { DeepAnalysisButton } from '@/components/article/DeepAnalysisButton';
import { useDeepAnalysisTask } from '@/hooks/useDeepAnalysisTask';

const DETAIL_PANEL_DEFAULT_WIDTH = 750;
const DETAIL_PANEL_MIN_WIDTH = 560;
/** 列表排版（推挤式三列）下面板可以更窄：折叠左栏 64 + 列表最小宽 420 + 边距 40 */
const DETAIL_PANEL_MIN_WIDTH_PUSH = 480;
const DETAIL_PUSH_RESERVED_WIDTH = 64 + 420 + 40;
const DETAIL_PANEL_WIDTH_STORAGE_KEY = 'storing:detail-panel-width';
const AI_POLL_TIMEOUT_MS = 90_000;

interface WechatDetailPanelProps {
  articleId: number | null;
  onClose: () => void;
  onMutate: (mutation?: ArticleListMutation) => void;
  isDesktop?: boolean;
}

function findCachedArticleListItem(cache: unknown, articleId: number | null) {
  if (!articleId || !cache || typeof (cache as any).keys !== 'function' || typeof (cache as any).get !== 'function') {
    return null;
  }

  for (const key of (cache as any).keys()) {
    if (typeof key !== 'string' || !key.startsWith('articles:')) continue;
    const state = (cache as any).get(key);
    // SWR v2 的 cache.get(key) 返回 { data, error, ... }，需先解包 data
    const list = state?.data ?? state;
    const article = list?.articles?.find?.((item: any) => item?.id === articleId);
    if (article) return article;
  }

  return null;
}

function isMeaningfulContentElement(element: Element) {
  const text = element.textContent?.replace(/\s+/g, '').trim() || '';
  if (text.length > 0) return true;

  return Array.from(element.querySelectorAll('img')).some((image) => {
    const src = image.getAttribute('src') || image.getAttribute('data-src') || '';
    const alt = image.getAttribute('alt') || '';
    return Boolean(src && !/cover_image|avatar/i.test(alt));
  });
}

function isLeadingCoverBlock(element: Element) {
  const text = element.textContent?.replace(/\s+/g, '').trim() || '';
  const images = Array.from(element.querySelectorAll('img'));
  if (text || images.length !== 1) return false;

  const image = images[0];
  const imageClass = image.getAttribute('class') || '';
  const alt = image.getAttribute('alt') || '';
  return (
    /cover_image|avatar/i.test(alt) ||
    image.hasAttribute('data-cropselx2') ||
    imageClass.includes('rich_pages') ||
    imageClass.includes('wxw-img')
  );
}

function isLeadingPromoBlock(element: Element) {
  const text = element.textContent?.replace(/\s+/g, ' ').trim() || '';
  return /飞书云文档|更多玩法应用案例|复制：?https?:\/\//.test(text);
}

function getArticleDisplayTime(article: any) {
  return article?.publishTime || (article?.isArchived ? article?.archivedAt || null : null);
}

function sleep(ms: number) {
  return new Promise<void>((resolve) => setTimeout(resolve, ms));
}

async function waitForArticleAiCompletion(articleId: number) {
  const startedAt = Date.now();
  const controller = new AbortController();
  let delay = 1500;

  try {
    // 只轮询几百字节的 /articles/:id/meta，不再每 1s 拉取整篇数 MB 正文 HTML
    let latest = await api.getArticleMeta(articleId, controller.signal);

    while (
      (latest.aiStatus === 'queued' || latest.aiStatus === 'running')
      && Date.now() - startedAt < AI_POLL_TIMEOUT_MS
    ) {
      await sleep(delay);
      delay = Math.min(5000, Math.round(delay * 1.6));
      latest = await api.getArticleMeta(articleId, controller.signal);
    }

    return latest;
  } finally {
    controller.abort();
  }
}

function getAiStatusIndicator(status: string | null | undefined) {
  if (status === 'queued') {
    return { label: '排队中', tone: 'pending', icon: <ClockCircleOutlined /> };
  }
  if (status === 'running') {
    return { label: '生成中', tone: 'running', icon: <LoadingOutlined spin /> };
  }
  if (status === 'failed') {
    return { label: '生成失败', tone: 'failed', icon: <ExclamationCircleOutlined /> };
  }
  if (status === 'not_configured') {
    return { label: '未配置模型', tone: 'muted', icon: <InfoCircleOutlined /> };
  }
  if (status === 'disabled') {
    return { label: '自动生成已关闭', tone: 'muted', icon: <InfoCircleOutlined /> };
  }
  return null;
}

function formatAiTokenCount(tokenCount: number | null | undefined) {
  if (tokenCount === null || tokenCount === undefined) return null;
  return new Intl.NumberFormat('zh-CN').format(tokenCount);
}

function formatArticleHeaderTime(dateStr: string | null) {
  if (!dateStr) return '';
  const date = new Date(dateStr);
  if (Number.isNaN(date.getTime())) return '';
  const year = date.getFullYear();
  const month = date.getMonth() + 1;
  const day = date.getDate();
  const hours = String(date.getHours()).padStart(2, '0');
  const minutes = String(date.getMinutes()).padStart(2, '0');
  return `${year}年${month}月${day}日 ${hours}:${minutes}`;
}

function preserveInlineArticleVisualStyles(root: Element) {
  const backgroundStyleProps = [
    'background',
    'background-color',
    'background-image',
    'background-position',
    'background-size',
    'background-repeat',
  ];

  root.querySelectorAll<HTMLElement>('[style]').forEach((element) => {
    const inlineBackground = element.style.getPropertyValue('background');
    const inlineBackgroundImage = element.style.getPropertyValue('background-image');
    const hasInlineBackground = Boolean(
      inlineBackgroundImage && inlineBackgroundImage !== 'none'
      || /(?:linear-gradient|radial-gradient|url\()/i.test(inlineBackground)
    );

    if (!hasInlineBackground) return;

    backgroundStyleProps.forEach((property) => {
      const value = element.style.getPropertyValue(property);
      if (value) element.style.setProperty(property, value, 'important');
    });

    const color = element.style.getPropertyValue('color');
    if (color) element.style.setProperty('color', color, 'important');
  });
}

function removeCapturedPageChrome(root: Document | Element) {
  root
    .querySelectorAll(
      [
        '#header',
        '#footer',
        '#masthead',
        '#colophon',
        '.site-header',
        '.site-footer',
        '.primary-navigation',
        '.secondary-navigation',
        '.main-navigation',
        '.mobile-navigation',
        '.navigation',
        '.navbar',
        '.nav-menu',
        '.fixed-header',
        '.fixed-footer',
        '.fixed-bottom',
        '[role="navigation"]',
        '[role="banner"]',
        '[role="contentinfo"]',
      ].join(',')
    )
    .forEach((node) => node.remove());
}

function scopeCapturedCss(css: string) {
  return css
    .replace(/\/\*[\s\S]*?\*\//g, '')
    .replace(/@(?:font-face|keyframes|-webkit-keyframes)[\s\S]*?\}\s*/g, '')
    .replace(/([^{}@]+)\{([^{}]*)\}/g, (match, selectorText: string, body: string) => {
      const scopedSelectors = selectorText
        .split(',')
        .map((selector) => selector.trim())
        .filter(Boolean)
        .map((selector) => {
          if (/^(html|body|:root)(?:\b|[\s.#[:>+~])/.test(selector)) {
            return selector.replace(/^(html|body|:root)/, '.manual-capture-page');
          }
          if (selector.startsWith('.manual-capture-page')) return selector;
          return `.manual-capture-page ${selector}`;
        });

      if (scopedSelectors.length === 0) return match;

      const safeBody = body
        .replace(/position\s*:\s*(fixed|sticky)\s*!?/gi, 'position: static !')
        .replace(/overflow(?:-y)?\s*:\s*(auto|scroll)\s*!?/gi, 'overflow: visible !')
        .replace(/height\s*:\s*100vh\s*!?/gi, 'height: auto !')
        .replace(/min-height\s*:\s*100vh\s*!?/gi, 'min-height: 0 !');

      return `${scopedSelectors.join(', ')} {${safeBody}}`;
    });
}

function getReadableArticleHtml(html: string) {
  if (typeof document === 'undefined' || !html.trim()) return html;

  // 微信聊天记录是服务端定制排版，样式内嵌在 <style> 中：
  // 通用清洗会剥掉样式标签，必须原样保留。仅剔除可执行脚本/事件，不动排版。
  if (html.includes('class="wechat-chat"') || html.includes("class='wechat-chat'")) {
    return sanitizeArticleHtml(html);
  }

  if (html.includes('data-storing-capture="singlefile"') || html.includes("data-storing-capture='singlefile'")) {
    const parsed = new DOMParser().parseFromString(html, 'text/html');
    parsed.querySelectorAll('script,noscript').forEach((node) => node.remove());
    removeCapturedPageChrome(parsed);
    parsed.querySelectorAll('a[href]').forEach((link) => {
      link.setAttribute('target', '_blank');
      link.setAttribute('rel', 'noopener noreferrer');
    });

    const styles = Array.from(parsed.head.querySelectorAll('style'))
      .map((style) => `<style data-manual-capture-style="true">${scopeCapturedCss(style.textContent || '')}</style>`)
      .join('\n');
    const body = parsed.body;
    const wrapper = document.createElement('div');
    wrapper.className = 'manual-capture-page';
    wrapper.setAttribute('data-capture-source', parsed.documentElement.getAttribute('data-capture-source') || '');
    wrapper.innerHTML = body.innerHTML;

    return [styles, wrapper.outerHTML].filter(Boolean).join('\n').trim() || html;
  }

  // 用 DOMParser 安全解析，绝不在挂载节点上直接 innerHTML 解析执行（避免 <img onerror> 等 XSS）
  const container = new DOMParser().parseFromString(html, 'text/html').body;
  if (container.querySelector('.manual-capture-page')) {
    container.querySelectorAll('script,noscript').forEach((node) => node.remove());
    removeCapturedPageChrome(container);
    stripExecutableContent(container);
    return container.innerHTML.trim() || html;
  }
  const contentRoot = container.querySelector<HTMLElement>('#js_content') ?? container;

  contentRoot
    .querySelectorAll(
      [
        'script',
        'style',
        'iframe',
        '#js_row_immersive_stream_wrap',
        '.wx_row_immersive_stream_wrap',
        '#js_novel_card',
        '.novel-card',
        '.rich_media_tool',
        '.rich_media_extra',
        '.qr_code_pc_outer',
      ].join(',')
    )
    .forEach((node) => node.remove());

  if (contentRoot.firstElementChild && isLeadingCoverBlock(contentRoot.firstElementChild)) {
    contentRoot.firstElementChild.remove();
  }

  while (contentRoot.firstElementChild && isLeadingPromoBlock(contentRoot.firstElementChild)) {
    contentRoot.firstElementChild.remove();
  }

  while (contentRoot.firstElementChild && !isMeaningfulContentElement(contentRoot.firstElementChild)) {
    contentRoot.firstElementChild.remove();
  }

  preserveInlineArticleVisualStyles(contentRoot);
  stripExecutableContent(contentRoot);

  return contentRoot.innerHTML.trim() || html;
}

function isSingleFileCaptureHtml(html?: string | null) {
  if (!html) return false;
  return html.includes('data-storing-capture="singlefile"') || html.includes("data-storing-capture='singlefile'");
}

function isLikelyAdElement(element: Element) {
  const attrs = [
    element.id,
    element.className,
    element.getAttribute('name'),
    element.getAttribute('src'),
    element.getAttribute('data-ad-client'),
    element.getAttribute('data-ad-slot'),
  ]
    .filter(Boolean)
    .join(' ')
    .toLowerCase();

  return /aswift|adsbygoogle|doubleclick|googlesyndication|google_ads|google-auto-placed|adslot|ad-slot|advert/i.test(attrs);
}

function hasMeaningfulContent(element: Element) {
  if (element.querySelector('img,video,canvas,svg,picture,object,embed')) return true;
  const text = element.textContent?.replace(/\s+/g, '') || '';
  return text.length > 0;
}

function pruneEmptyAdAncestors(start: Element | null) {
  let current = start;
  while (current && current.tagName !== 'BODY') {
    const parent = current.parentElement;
    if (!isLikelyAdElement(current) && hasMeaningfulContent(current)) break;
    current.remove();
    current = parent;
  }
}

function removeCapturedAdPlaceholders(root: Document) {
  const adNodes = Array.from(
    root.querySelectorAll(
      [
        'iframe[id^="aswift_"]',
        'iframe[name^="aswift_"]',
        'iframe[src*="googlesyndication"]',
        'iframe[src*="doubleclick"]',
        'iframe[src="about:blank"]',
        'ins.adsbygoogle',
        '.adsbygoogle',
        '[id*="google_ads_iframe"]',
        '[class*="google-auto-placed"]',
        '[data-ad-client]',
        '[data-ad-slot]',
      ].join(',')
    )
  );

  adNodes.forEach((node) => {
    const parent = node.parentElement;
    node.remove();
    pruneEmptyAdAncestors(parent);
  });
}

function createCapturedFrameHtml(html: string) {
  if (typeof document === 'undefined' || !html.trim()) return html;

  const parsed = new DOMParser().parseFromString(html, 'text/html');
  parsed
    .querySelectorAll('meta[http-equiv="content-security-policy" i]')
    .forEach((node) => node.remove());
  removeCapturedAdPlaceholders(parsed);
  parsed.querySelectorAll('a[href]').forEach((link) => {
    link.setAttribute('target', '_blank');
    link.setAttribute('rel', 'noopener noreferrer');
  });

  let base = parsed.head.querySelector('base');
  if (!base) {
    base = parsed.createElement('base');
    parsed.head.prepend(base);
  }
  base.setAttribute('target', '_blank');
  parsed.querySelectorAll('img').forEach((image) => normalizeCapturedImage(image));

  const style = parsed.createElement('style');
  style.setAttribute('data-storing-frame-guard', 'true');
  style.textContent = `
    html, body { min-height: 0 !important; }
    body { margin: 0; overflow-x: hidden; }
    img, video, canvas, svg {
      display: block !important;
      max-width: 100% !important;
      height: auto !important;
      opacity: 1 !important;
      visibility: visible !important;
    }
  `;
  parsed.head.append(style);

  return `<!doctype html>\n${parsed.documentElement.outerHTML}`;
}

function normalizeCapturedImage(image: HTMLImageElement) {
  const candidateAttrs = ['src', 'data-src', 'data-original', 'data-lazy-src', 'data-actualsrc', 'data-url'];
  const currentSrc = image.getAttribute('src') || '';
  const candidate = candidateAttrs
    .map((attr) => image.getAttribute(attr)?.trim())
    .find((value) => value && !value.startsWith('data:'))
    || image.closest<HTMLElement>('[data-src]')?.getAttribute('data-src')?.trim();

  if (candidate && (!currentSrc || currentSrc.startsWith('data:'))) {
    image.setAttribute('src', candidate.startsWith('//') ? `https:${candidate}` : candidate);
  } else if (currentSrc.startsWith('//')) {
    image.setAttribute('src', `https:${currentSrc}`);
  }

  image.setAttribute('loading', 'eager');
  image.setAttribute('decoding', image.getAttribute('decoding') || 'async');
  image.setAttribute('referrerpolicy', 'no-referrer');
  image.removeAttribute('srcset');
  image.removeAttribute('data-src');
  image.removeAttribute('data-original');
  image.removeAttribute('data-lazy-src');
  image.removeAttribute('data-actualsrc');
  image.removeAttribute('data-url');
}

function initializeCapturedCarousels(doc: Document, onChange: () => void) {
  Array.from(doc.querySelectorAll<HTMLElement>('.share_media_swiper_wrp')).forEach((root) => {
    const legacyItems = Array.from(root.querySelectorAll<HTMLElement>('#img_list .swiper_item'));
    const directItems = Array.from(root.querySelectorAll<HTMLElement>('.share_media .swiper_item'));
    const items = legacyItems.length > 1 ? legacyItems : directItems;
    const media = root.querySelector<HTMLElement>('.share_media');
    const indicatorWrap = root.querySelector<HTMLElement>('.swiper_indicator_wrp_pc');
    const indicators = Array.from(root.querySelectorAll<HTMLElement>('.swiper_indicator_item_pc'));
    if (!media || !indicatorWrap || items.length < 2 || items.length !== indicators.length) return;

    // SingleFile can preserve an extra static one-image carousel immediately
    // before the actual carousel. Its absolute image layer remains painted
    // above this root, so remove only that non-interactive placeholder.
    const placeholderCarousels = Array.from(root.parentElement?.querySelectorAll<HTMLElement>('.share_media_swiper_wrp') ?? []);
    placeholderCarousels.forEach((placeholder) => {
      if (placeholder === root) return;

      const placeholderItems = placeholder.querySelectorAll('.swiper_item');
      const placeholderIndicators = placeholder.querySelectorAll('.swiper_indicator_item_pc');
      if (placeholderItems.length <= 1 && placeholderIndicators.length === 0) {
        placeholder.style.display = 'none';
        placeholder.setAttribute('aria-hidden', 'true');
      }
    });

    const imageSources = items.map((item) => {
      const image = item.querySelector<HTMLImageElement>('img');
      if (image) normalizeCapturedImage(image);
      return image?.getAttribute('src') || item.getAttribute('data-src') || '';
    });
    if (imageSources.some((src) => !src || src.startsWith('data:'))) return;

    const stage = doc.createElement('div');
    stage.className = 'storing-captured-carousel-stage';
    stage.style.cssText = 'display:flex;align-items:center;justify-content:center;width:100%;height:100%;overflow:hidden;background:inherit;';
    const stageImage = doc.createElement('img');
    stageImage.style.cssText = 'display:block;max-width:100%;max-height:100%;width:auto;height:auto;object-fit:contain;';
    stageImage.setAttribute('referrerpolicy', 'no-referrer');
    stage.append(stageImage);
    media.replaceChildren(stage);

    if (doc.defaultView?.getComputedStyle(indicatorWrap).position === 'static') {
      indicatorWrap.style.position = 'relative';
    }
    indicatorWrap.style.zIndex = '10';
    indicatorWrap.style.pointerEvents = 'auto';

    const currentIndex = Math.max(0, indicators.findIndex((indicator) => indicator.classList.contains('swiper_indicator_item_pc_current')));
    const select = (index: number) => {
      stageImage.setAttribute('src', imageSources[index]);
      stageImage.setAttribute('alt', `第 ${index + 1} 张图片`);
      indicators.forEach((indicator, indicatorIndex) => {
        const selected = indicatorIndex === index;
        indicator.classList.toggle('swiper_indicator_item_pc_current', selected);
        indicator.setAttribute('aria-current', selected ? 'true' : 'false');
      });
      onChange();
    };

    indicators.forEach((indicator, index) => {
      indicator.setAttribute('role', 'button');
      indicator.setAttribute('tabindex', '0');
      indicator.setAttribute('aria-label', `查看第 ${index + 1} 张图片`);
      indicator.addEventListener('click', (event) => {
        event.preventDefault();
        select(index);
      });
      indicator.addEventListener('keydown', (event) => {
        if (event.key !== 'Enter' && event.key !== ' ') return;
        event.preventDefault();
        select(index);
      });
    });

    // The captured WeChat carousel keeps an absolute main-image overlay above
    // its number strip. Capture the click at the carousel root and map a click
    // within the strip's visual band back to its thumbnail index.
    root.addEventListener('click', (event) => {
      const target = event.target as HTMLElement | null;
      if (target?.closest('.swiper_indicator_item_pc')) return;

      const indicatorBounds = indicatorWrap.getBoundingClientRect();
      const inIndicatorBand = event.clientY >= indicatorBounds.top - 16 && event.clientY <= indicatorBounds.bottom + 16;
      if (!inIndicatorBand || indicatorBounds.width <= 0) return;

      const index = Math.min(items.length - 1, Math.max(0, Math.floor(
        ((event.clientX - indicatorBounds.left) / indicatorBounds.width) * items.length
      )));
      select(index);
    });

    select(currentIndex);
  });
}

function CapturedArticleFrame({ html, title }: { html: string; title?: string | null }) {
  const iframeRef = useRef<HTMLIFrameElement>(null);
  const resizeObserverRef = useRef<ResizeObserver | null>(null);
  const srcDoc = useMemo(() => createCapturedFrameHtml(html), [html]);

  const updateHeight = useCallback(() => {
    const iframe = iframeRef.current;
    const doc = iframe?.contentDocument;
    if (!iframe || !doc) return;

    const body = doc.body;
    const documentElement = doc.documentElement;
    const height = Math.max(
      body?.scrollHeight || 0,
      body?.offsetHeight || 0,
      documentElement?.scrollHeight || 0,
      documentElement?.offsetHeight || 0,
      420
    );
    iframe.style.height = `${height}px`;
  }, []);

  const handleLoad = useCallback(() => {
    const iframe = iframeRef.current;
    const doc = iframe?.contentDocument;
    if (!iframe || !doc) return;

    updateHeight();
    initializeCapturedCarousels(doc, updateHeight);
    resizeObserverRef.current?.disconnect();

    if (typeof ResizeObserver !== 'undefined') {
      const observer = new ResizeObserver(updateHeight);
      if (doc.body) observer.observe(doc.body);
      if (doc.documentElement) observer.observe(doc.documentElement);
      observer.observe(iframe);
      resizeObserverRef.current = observer;
    }

    Array.from(doc.images).forEach((image) => {
      if (image.complete) return;
      image.addEventListener('load', updateHeight, { once: true });
      image.addEventListener('error', updateHeight, { once: true });
    });

    window.setTimeout(updateHeight, 120);
    window.setTimeout(updateHeight, 600);
  }, [updateHeight]);

  useEffect(() => {
    return () => resizeObserverRef.current?.disconnect();
  }, []);

  return (
    <iframe
      ref={iframeRef}
      className="captured-page-frame"
      title={title ? `${title} - 网页镜像` : '网页镜像'}
      srcDoc={srcDoc}
      sandbox="allow-same-origin allow-popups allow-popups-to-escape-sandbox"
      scrolling="no"
      onLoad={handleLoad}
    />
  );
}

export function WechatDetailPanel({ articleId, onClose, onMutate, isDesktop }: WechatDetailPanelProps) {
  const htmlVariant = isDesktop ? 'desktop' : 'mobile';
  const { data: article, error: articleError, isLoading, mutate: mutateArticle } = useArticle(articleId, 'html', htmlVariant);
  const { data: articleMeta } = useArticleMeta(articleId);
  const { mutate: globalMutate, cache } = useSWRConfig();
  const { showToast } = useToast();
  const { isAuthenticated, user } = useAuth();
  const { saveBookmark } = useBookmark();
  const { layout } = useTheme();
  // 列表排版为推挤式三列：去掉遮罩、保留顶栏、内容区预留右侧空间
  const isPushMode = isDesktop === true && layout === 'list';

  // 滚动位置追踪
  const scrollPositionRef = useRef(0);
  const contentRef = useRef<HTMLDivElement>(null);
  const appliedSharedScrollRef = useRef<string | null>(null);
  const dragStateRef = useRef<{ pointerId: number; handle: HTMLButtonElement; startX: number; startWidth: number } | null>(null);
  const cleanupResizeDragRef = useRef<(() => void) | null>(null);
  const overlayRef = useRef<HTMLDivElement>(null);
  const dragWidthRef = useRef(DETAIL_PANEL_DEFAULT_WIDTH);
  const [galleryImages, setGalleryImages] = useState<string[]>([]);
  const [galleryIndex, setGalleryIndex] = useState<number | null>(null);
  const [detailPanelWidth, setDetailPanelWidth] = useState(DETAIL_PANEL_DEFAULT_WIDTH);
  const [isDetailPanelFullscreen, setIsDetailPanelFullscreen] = useState(false);
  const [isResizingDetailPanel, setIsResizingDetailPanel] = useState(false);
  const isManualCapturedArticle = useMemo(() => isSingleFileCaptureHtml(article?.contentHtml), [article?.contentHtml]);
  const detailCoverImage = article?.coverImage || article?.cover_image || null;
  const readableContentHtml = useMemo(
    () => (article?.contentHtml && !isManualCapturedArticle ? getReadableArticleHtml(article.contentHtml) : ''),
    [article?.contentHtml, isManualCapturedArticle]
  );
  const cachedArticle = useMemo(() => findCachedArticleListItem(cache, articleId), [cache, articleId]);
  const fallbackArticle = articleMeta || cachedArticle;

  // 列表排版下左栏会自动折叠成图标条，这里按「折叠左栏 + 列表最小宽 + 边距」夹取面板宽度
  const detailPanelMinWidth = isPushMode ? DETAIL_PANEL_MIN_WIDTH_PUSH : DETAIL_PANEL_MIN_WIDTH;
  const getDetailPanelMaxWidth = useCallback(() => (isPushMode
    ? Math.max(DETAIL_PANEL_MIN_WIDTH_PUSH, window.innerWidth - DETAIL_PUSH_RESERVED_WIDTH)
    : Math.max(DETAIL_PANEL_MIN_WIDTH, window.innerWidth - 96)), [isPushMode]);

  // 监听滚动位置
  useEffect(() => {
    const content = contentRef.current;
    if (!content || !articleId) return;

    const handleScroll = () => {
      scrollPositionRef.current = content.scrollTop;
    };

    content.addEventListener('scroll', handleScroll, { passive: true });
    return () => content.removeEventListener('scroll', handleScroll);
  }, [articleId]);

  useEffect(() => {
    if (!articleId || isLoading || !readableContentHtml) return;

    const params = new URLSearchParams(window.location.search);
    const articleParam = params.get('article');
    const scrollParam = params.get('scroll');
    const sharedArticleId = articleParam ? Number(articleParam) : NaN;
    const scrollPosition = scrollParam ? Number(scrollParam) : NaN;

    if (
      sharedArticleId !== articleId ||
      !Number.isFinite(scrollPosition) ||
      scrollPosition <= 0
    ) {
      return;
    }

    const scrollKey = `${articleId}:${Math.round(scrollPosition)}`;
    if (appliedSharedScrollRef.current === scrollKey) return;
    appliedSharedScrollRef.current = scrollKey;

    const content = contentRef.current;
    if (!content) return;

    let stopped = false;
    const startedAt = Date.now();
    const maxDuration = 9000;

    const applyScroll = () => {
      if (stopped) return;

      const maxScrollTop = Math.max(0, content.scrollHeight - content.clientHeight);
      content.scrollTop = Math.min(scrollPosition, maxScrollTop);

      const reachedTarget = Math.abs(content.scrollTop - scrollPosition) <= 4;
      const canScrollThatFar = maxScrollTop >= scrollPosition - 4;
      const timedOut = Date.now() - startedAt > maxDuration;

      if ((!reachedTarget || !canScrollThatFar) && !timedOut) {
        window.requestAnimationFrame(applyScroll);
      }
    };

    window.requestAnimationFrame(applyScroll);

    const articleBody = content.querySelector('.article-body');
    const images = Array.from(articleBody?.querySelectorAll('img') ?? []);
    images.forEach((img) => {
      if (!img.complete) img.addEventListener('load', applyScroll, { once: true });
    });

    return () => {
      stopped = true;
      images.forEach((img) => img.removeEventListener('load', applyScroll));
    };
  }, [articleId, readableContentHtml, isLoading]);

  function refreshCounts() {
    globalMutate(isCountsKey);
    globalMutate((key) => typeof key === 'string' && key.startsWith('sources:'));
  }

  useEffect(() => {
    if (articleId) {
      const scrollbarWidth = window.innerWidth - document.documentElement.clientWidth;
      const previousHtmlOverflow = document.documentElement.style.overflow;
      const previousHtmlPaddingRight = document.documentElement.style.paddingRight;
      const previousBodyOverflow = document.body.style.overflow;
      const previousBodyPaddingRight = document.body.style.paddingRight;
      document.documentElement.style.overflow = 'hidden';
      document.body.style.overflow = 'hidden';
      if (scrollbarWidth > 0) {
        document.documentElement.style.paddingRight = `${scrollbarWidth}px`;
        document.body.style.paddingRight = `${scrollbarWidth}px`;
      }
      document.body.classList.add('detail-panel-open');
      return () => {
        document.documentElement.style.overflow = previousHtmlOverflow;
        document.documentElement.style.paddingRight = previousHtmlPaddingRight;
        document.body.style.overflow = previousBodyOverflow;
        document.body.style.paddingRight = previousBodyPaddingRight;
        document.body.classList.remove('detail-panel-open');
      };
    }
  }, [articleId]);

  const getScrollPosition = () => scrollPositionRef.current;

  useEffect(() => {
    if (typeof window === 'undefined' || !isDesktop) return;

    const savedWidth = Number(window.localStorage.getItem(DETAIL_PANEL_WIDTH_STORAGE_KEY));
    const maxWidth = getDetailPanelMaxWidth();
    // 没有存过宽度时也要按当前排版夹取一次，否则推挤式三列里中栏会被压没
    setDetailPanelWidth((current) => {
      const base = Number.isFinite(savedWidth) && savedWidth > 0 ? savedWidth : current;
      return Math.min(Math.max(base, detailPanelMinWidth), maxWidth);
    });
  }, [isDesktop, detailPanelMinWidth, getDetailPanelMaxWidth]);

  useEffect(() => {
    if (!isDesktop) return;

    const handleResize = () => {
      setDetailPanelWidth((width) => Math.min(width, getDetailPanelMaxWidth()));
    };

    window.addEventListener('resize', handleResize);
    return () => window.removeEventListener('resize', handleResize);
  }, [isDesktop, getDetailPanelMaxWidth]);

  useEffect(() => {
    return () => cleanupResizeDragRef.current?.();
  }, []);

  const currentDetailPanelWidth = isDetailPanelFullscreen
    ? (typeof window === 'undefined' ? '100vw' : `${window.innerWidth}px`)
    : `${detailPanelWidth}px`;

  // 推挤式三列：把面板宽度暴露到 body 上，让内容区预留出右侧空间
  useEffect(() => {
    if (!isPushMode || !articleId) return;
    document.body.style.setProperty('--detail-panel-current-width', currentDetailPanelWidth);
    return () => {
      document.body.style.removeProperty('--detail-panel-current-width');
    };
  }, [isPushMode, articleId, currentDetailPanelWidth]);

  // 推挤式三列没有可点的遮罩，用 Esc 关闭；弹窗/图集打开时让它们自己处理
  useEffect(() => {
    if (!isPushMode || !articleId) return;
    const handleKeyDown = (event: KeyboardEvent) => {
      if (event.key !== 'Escape') return;
      if (galleryIndex !== null) return;
      if (document.querySelector('[aria-modal="true"], .image-gallery-lightbox')) return;
      onClose();
    };
    document.addEventListener('keydown', handleKeyDown);
    return () => document.removeEventListener('keydown', handleKeyDown);
  }, [isPushMode, articleId, galleryIndex, onClose]);

  const handleResizePointerDown = (event: ReactPointerEvent<HTMLButtonElement>) => {
    if (!isDesktop) return;
    event.preventDefault();
    event.stopPropagation();

    cleanupResizeDragRef.current?.();
    const handle = event.currentTarget;
    try {
      handle.setPointerCapture(event.pointerId);
    } catch {
      // Pointer capture can fail if the browser has already cancelled the pointer.
    }

    dragStateRef.current = {
      pointerId: event.pointerId,
      handle,
      startX: event.clientX,
      startWidth: isDetailPanelFullscreen ? window.innerWidth : detailPanelWidth,
    };
    dragWidthRef.current = dragStateRef.current.startWidth;
    setIsResizingDetailPanel(true);

    // 拖拽过程直接写 DOM/CSS 变量，不逐帧 setState，避免 3000+ 行面板整页重渲染
    const applyWidth = (width: number) => {
      dragWidthRef.current = width;
      const px = `${width}px`;
      const panel = contentRef.current;
      if (panel) {
        panel.style.width = px;
        panel.style.setProperty('--detail-panel-current-width', px);
      }
      document.body.style.setProperty('--detail-panel-current-width', px);
      if (overlayRef.current) overlayRef.current.style.right = px;
    };

    const handlePointerMove = (moveEvent: PointerEvent) => {
      const state = dragStateRef.current;
      if (!state) return;
      if (moveEvent.pointerId !== state.pointerId) return;

      const maxWidth = getDetailPanelMaxWidth();
      const nextWidth = state.startWidth + (state.startX - moveEvent.clientX);
      if (isDetailPanelFullscreen) setIsDetailPanelFullscreen(false);
      applyWidth(Math.min(Math.max(nextWidth, detailPanelMinWidth), maxWidth));
    };

    const finishResize = (finishEvent?: Event) => {
      const state = dragStateRef.current;
      if (
        state
        && finishEvent instanceof PointerEvent
        && finishEvent.pointerId !== state.pointerId
      ) {
        return;
      }
      dragStateRef.current = null;
      // 仅在松手时提交一次 state，触发 React 重渲染
      setDetailPanelWidth(dragWidthRef.current);
      setIsResizingDetailPanel(false);
      cleanupResizeDragRef.current = null;
      window.removeEventListener('pointermove', handlePointerMove);
      window.removeEventListener('pointerup', finishResize);
      window.removeEventListener('pointercancel', finishResize);
      window.removeEventListener('blur', finishResize);
      handle.removeEventListener('lostpointercapture', finishResize);
      if (state?.handle.hasPointerCapture?.(state.pointerId)) {
        try {
          state.handle.releasePointerCapture(state.pointerId);
        } catch {
          // The browser may already have released capture.
        }
      }

      setDetailPanelWidth((width) => {
        window.localStorage.setItem(DETAIL_PANEL_WIDTH_STORAGE_KEY, String(Math.round(width)));
        return width;
      });
    };

    window.addEventListener('pointermove', handlePointerMove);
    window.addEventListener('pointerup', finishResize);
    window.addEventListener('pointercancel', finishResize);
    window.addEventListener('blur', finishResize);
    handle.addEventListener('lostpointercapture', finishResize);
    cleanupResizeDragRef.current = finishResize;
  };

  const handleResizeDoubleClick = (event: ReactMouseEvent<HTMLButtonElement>) => {
    if (!isDesktop) return;
    event.preventDefault();
    event.stopPropagation();
    setIsDetailPanelFullscreen((value) => !value);
  };

  const openImageGallery = (img: HTMLImageElement) => {
    const container = contentRef.current?.querySelector('.article-body');
    if (!container) return;

    const imgs = Array.from(container.querySelectorAll('img')) as HTMLImageElement[];
    const imageUrls = imgs.map((img) => img.currentSrc || img.src).filter(Boolean);
    const index = Math.max(0, imgs.indexOf(img));
    setGalleryImages(imageUrls);
    setGalleryIndex(index);
  };

  if (!articleId) return null;

  // 桌面端：右侧面板样式
  if (isDesktop) {
    return (
      <>
        {/* 遮罩层：列表排版是推挤式三列，不加遮罩 */}
        {!isPushMode && (
          <div
            ref={overlayRef}
            className="detail-panel-overlay"
            onClick={onClose}
            style={{
              position: 'fixed',
              top: 0,
              left: 0,
              right: currentDetailPanelWidth,
              bottom: 0,
              background: 'rgba(0, 0, 0, 0.3)',
              backdropFilter: 'blur(2px)',
              zIndex: 1400,
            }}
          />
        )}
        {/* 详情面板 */}
        <div
          ref={contentRef}
          className={`detail-panel wechat-detail-panel${isDetailPanelFullscreen ? ' detail-panel--fullscreen' : ''}${isResizingDetailPanel ? ' detail-panel--resizing' : ''}`}
          data-scroll-container="detail"
          style={{
            position: 'fixed',
            top: 0,
            right: 0,
            width: currentDetailPanelWidth,
            ['--detail-panel-current-width' as string]: currentDetailPanelWidth,
            height: '100vh',
            background: 'var(--card-bg)',
            borderLeft: '1px solid var(--divider)',
            zIndex: 1500,
            overflowY: 'auto',
          }}
        >
          <DetailContent
            article={article}
            fallbackArticle={fallbackArticle}
            readableContentHtml={readableContentHtml}
            coverImage={detailCoverImage}
            articleError={articleError}
            isLoading={isLoading}
            onClose={onClose}
            onMutate={onMutate}
            mutateArticle={mutateArticle}
            showToast={showToast}
            isAuthenticated={isAuthenticated}
            userId={user?.id}
            htmlVariant={htmlVariant}
            refreshCounts={refreshCounts}
            getScrollPosition={getScrollPosition}
            saveBookmark={saveBookmark}
            onOpenImageGallery={openImageGallery}
            contentRef={contentRef}
          />
        </div>
        <button
          type="button"
          className={`detail-panel-resize-handle${isDetailPanelFullscreen ? ' detail-panel-resize-handle--fullscreen' : ''}${isResizingDetailPanel ? ' detail-panel-resize-handle--active' : ''}`}
          aria-label={isDetailPanelFullscreen ? '双击恢复详情页宽度，拖动调整宽度' : '拖动调整详情页宽度，双击全屏'}
          title={isDetailPanelFullscreen ? '双击恢复，拖动调整宽度' : '拖动调宽，双击全屏'}
          style={{ ['--detail-panel-current-width' as string]: currentDetailPanelWidth }}
          onPointerDown={handleResizePointerDown}
          onDoubleClick={handleResizeDoubleClick}
        />
        {galleryIndex !== null && (
          <ImageGalleryLightbox
            images={galleryImages}
            index={galleryIndex}
            onIndexChange={setGalleryIndex}
            onClose={() => setGalleryIndex(null)}
          />
        )}
      </>
    );
  }

  // 移动端：全屏面板样式
  return (
    <div
      ref={contentRef}
      className="detail-panel wechat-detail-panel mobile-detail-panel"
      data-scroll-container="detail"
      onClick={(e) => {
        if (e.target === e.currentTarget) onClose();
      }}
      style={{
        position: 'fixed',
        top: 0,
        left: 0,
        right: 0,
        bottom: 0,
        background: 'var(--card-bg)',
        zIndex: 1500,
        overflowY: 'auto',
      }}
    >
      <DetailContent
        article={article}
        fallbackArticle={fallbackArticle}
        readableContentHtml={readableContentHtml}
        coverImage={detailCoverImage}
        articleError={articleError}
        isLoading={isLoading}
        onClose={onClose}
        onMutate={onMutate}
        mutateArticle={mutateArticle}
        showToast={showToast}
        isAuthenticated={isAuthenticated}
        htmlVariant={htmlVariant}
        refreshCounts={refreshCounts}
        getScrollPosition={getScrollPosition}
        saveBookmark={saveBookmark}
        onOpenImageGallery={openImageGallery}
        contentRef={contentRef}
      />
      {galleryIndex !== null && (
        <ImageGalleryLightbox
          images={galleryImages}
          index={galleryIndex}
          onIndexChange={setGalleryIndex}
          onClose={() => setGalleryIndex(null)}
        />
      )}
    </div>
  );
}

function ImageGalleryLightbox({
  images,
  index,
  onIndexChange,
  onClose,
}: {
  images: string[];
  index: number;
  onIndexChange: (index: number) => void;
  onClose: () => void;
}) {
  const [scale, setScale] = useState(1);
  const [offset, setOffset] = useState({ x: 0, y: 0 });
  const ignoreNextClickRef = useRef(false);
  const lastImageTapAtRef = useRef(0);
  const gestureRef = useRef<{
    mode: 'idle' | 'swipe' | 'pan' | 'pinch';
    startX: number;
    startY: number;
    startOffsetX: number;
    startOffsetY: number;
    startDistance: number;
    startScale: number;
  }>({
    mode: 'idle',
    startX: 0,
    startY: 0,
    startOffsetX: 0,
    startOffsetY: 0,
    startDistance: 0,
    startScale: 1,
  });
  const hasPrevious = index > 0;
  const hasNext = index < images.length - 1;
  const imageUrl = images[index];

  useEffect(() => {
    setScale(1);
    setOffset({ x: 0, y: 0 });
    gestureRef.current.mode = 'idle';
  }, [index]);

  useEffect(() => {
    const previousOverflow = document.body.style.overflow;
    const previousTouchAction = document.body.style.touchAction;
    document.body.style.overflow = 'hidden';
    document.body.style.touchAction = 'none';
    return () => {
      document.body.style.overflow = previousOverflow;
      document.body.style.touchAction = previousTouchAction;
    };
  }, []);

  useEffect(() => {
    const handleKeyDown = (event: KeyboardEvent) => {
      if (event.key === 'Escape') onClose();
      if (event.key === 'ArrowLeft' && hasPrevious) onIndexChange(index - 1);
      if (event.key === 'ArrowRight' && hasNext) onIndexChange(index + 1);
      if ((event.key === '+' || event.key === '=') && scale < 4) setScale((value) => Math.min(4, value + 0.25));
      if (event.key === '-' && scale > 0.5) setScale((value) => {
        const nextScale = Math.max(0.5, value - 0.25);
        if (nextScale <= 1) setOffset({ x: 0, y: 0 });
        return nextScale;
      });
      if (event.key === '0') {
        setScale(1);
        setOffset({ x: 0, y: 0 });
      }
    };

    document.addEventListener('keydown', handleKeyDown);
    return () => document.removeEventListener('keydown', handleKeyDown);
  }, [hasNext, hasPrevious, index, onClose, onIndexChange, scale]);

  if (!imageUrl) return null;

  const goPrevious = () => {
    if (hasPrevious) onIndexChange(index - 1);
  };
  const goNext = () => {
    if (hasNext) onIndexChange(index + 1);
  };

  const toggleZoom = () => {
    setScale((value) => {
      const nextScale = value > 1 ? 1 : 2;
      if (nextScale === 1) setOffset({ x: 0, y: 0 });
      return nextScale;
    });
  };

  const resetGesture = () => {
    gestureRef.current.mode = 'idle';
    gestureRef.current.startDistance = 0;
  };

  const clampOffset = (x: number, y: number, nextScale = scale) => {
    if (nextScale <= 1) return { x: 0, y: 0 };
    const maxX = window.innerWidth * Math.min(0.72, (nextScale - 1) * 0.48);
    const maxY = window.innerHeight * Math.min(0.72, (nextScale - 1) * 0.48);
    return {
      x: Math.max(-maxX, Math.min(maxX, x)),
      y: Math.max(-maxY, Math.min(maxY, y)),
    };
  };

  const getTouchDistance = (touches: React.TouchList) => {
    const first = touches[0];
    const second = touches[1];
    if (!first || !second) return 0;
    return Math.hypot(first.clientX - second.clientX, first.clientY - second.clientY);
  };

  const lightbox = (
    <div
      className="image-gallery-lightbox"
      role="dialog"
      aria-modal="true"
      onClick={(event) => {
        if (ignoreNextClickRef.current) {
          ignoreNextClickRef.current = false;
          return;
        }
        if (event.target !== event.currentTarget) return;
        const clickX = event.clientX;
        const edgeWidth = window.innerWidth * 0.28;
        if (clickX < edgeWidth && hasPrevious) {
          goPrevious();
          return;
        }
        if (clickX > window.innerWidth - edgeWidth && hasNext) {
          goNext();
          return;
        }
        onClose();
      }}
      onDoubleClick={(event) => {
        event.preventDefault();
        toggleZoom();
      }}
      onWheel={(event) => {
        event.preventDefault();
        setScale((value) => {
          const nextScale = Math.min(4, Math.max(0.5, value + (event.deltaY < 0 ? 0.12 : -0.12)));
          if (nextScale <= 1) setOffset({ x: 0, y: 0 });
          return nextScale;
        });
      }}
      onTouchStart={(event) => {
        if (event.touches.length >= 2) {
          event.preventDefault();
          gestureRef.current = {
            mode: 'pinch',
            startX: 0,
            startY: 0,
            startOffsetX: offset.x,
            startOffsetY: offset.y,
            startDistance: getTouchDistance(event.touches),
            startScale: scale,
          };
          return;
        }

        const touch = event.touches[0];
        if (!touch) return;
        gestureRef.current = {
          mode: scale > 1 ? 'pan' : 'swipe',
          startX: touch.clientX,
          startY: touch.clientY,
          startOffsetX: offset.x,
          startOffsetY: offset.y,
          startDistance: 0,
          startScale: scale,
        };
      }}
      onTouchMove={(event) => {
        const gesture = gestureRef.current;
        if (gesture.mode === 'pinch' && event.touches.length >= 2) {
          event.preventDefault();
          ignoreNextClickRef.current = true;
          const distance = getTouchDistance(event.touches);
          if (!gesture.startDistance) return;
          const nextScale = Math.min(4, Math.max(1, gesture.startScale * (distance / gesture.startDistance)));
          setScale(nextScale);
          setOffset((value) => clampOffset(value.x, value.y, nextScale));
          return;
        }

        if (gesture.mode !== 'pan' || event.touches.length !== 1) return;
        event.preventDefault();
        ignoreNextClickRef.current = true;
        const touch = event.touches[0];
        if (!touch) return;
        const nextOffset = clampOffset(
          gesture.startOffsetX + touch.clientX - gesture.startX,
          gesture.startOffsetY + touch.clientY - gesture.startY
        );
        setOffset(nextOffset);
      }}
      onTouchEnd={(event) => {
        const gesture = gestureRef.current;
        if (gesture.mode === 'swipe') {
          const touch = event.changedTouches[0];
          const deltaX = (touch?.clientX ?? gesture.startX) - gesture.startX;
          const deltaY = (touch?.clientY ?? gesture.startY) - gesture.startY;
          if (Math.abs(deltaX) > 44 && Math.abs(deltaX) > Math.abs(deltaY) * 1.2) {
            ignoreNextClickRef.current = true;
            if (deltaX > 0) goPrevious();
            else goNext();
          } else if (Math.abs(deltaX) < 12 && Math.abs(deltaY) < 12 && event.target instanceof HTMLImageElement) {
            const now = Date.now();
            if (now - lastImageTapAtRef.current < 280) {
              event.preventDefault();
              ignoreNextClickRef.current = true;
              toggleZoom();
              lastImageTapAtRef.current = 0;
            } else {
              lastImageTapAtRef.current = now;
            }
          }
        }
        resetGesture();
      }}
      onTouchCancel={() => {
        resetGesture();
      }}
    >
      <button className="image-gallery-close" type="button" aria-label="关闭图片预览" onClick={onClose}>
        <CloseOutlined />
      </button>
      <div className="image-gallery-stage">
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img
          src={imageUrl}
          alt=""
          draggable={false}
          onClick={(event) => {
            event.stopPropagation();
          }}
          onDoubleClick={(event) => {
            event.preventDefault();
            event.stopPropagation();
            toggleZoom();
          }}
          style={{ transform: `translate3d(${offset.x}px, ${offset.y}px, 0) scale(${scale})` }}
        />
      </div>
    </div>
  );

  return createPortal(lightbox, document.body);
}

type ArticleView = 'inbox' | 'archive' | 'favorites';
type DeleteConfirmMode = 'archive-record' | 'favorite-record' | 'permanent';

type SharePosterState = {
  imageUrl: string;
  shareUrl: string;
  blob: Blob;
};

type ShareThemeSnapshot = {
  mode: 'light' | 'dark';
  scheme: ColorScheme;
  colors?: ShareThemeColors;
};

type ShareThemeColors = {
  bg: string;
  surface: string;
  surfaceAlt: string;
  cardBg: string;
  readingBg: string;
  fgTitle: string;
  fg: string;
  muted: string;
  border: string;
  glassBorder: string;
  accent: string;
  accentAlt: string;
};

type SharePosterPalette = {
  backgroundStops: [number, string][];
  aurora?: Array<{ x: number; y: number; radius: number; color: string }>;
  title: string;
  muted: string;
  body: string;
  border: string;
  card: string;
  cardInner: string;
  screenshotBackground: string;
  accent: string;
  qrDark: string;
  qrLight: string;
  shadow: string;
  label: string;
};

type SharePosterSubject =
  | { kind: 'selection'; text: string; paragraphs: string[]; beforeText: string; afterText: string }
  | { kind: 'cover'; imageUrl?: string | null };

function resolveCssColor(value: string, fallback: string) {
  if (!value) return fallback;
  const probe = document.createElement('span');
  probe.style.position = 'fixed';
  probe.style.left = '-10000px';
  probe.style.top = '0';
  probe.style.color = fallback;
  probe.style.color = value;
  document.body.appendChild(probe);
  const color = normalizeCanvasColor(getComputedStyle(probe).color || fallback);
  probe.remove();
  return color;
}

function normalizeCanvasColor(color: string) {
  const trimmed = color.trim();
  if (!trimmed.startsWith('oklch(')) return trimmed;

  const match = trimmed.match(/^oklch\(\s*([\d.]+%?)\s+([\d.]+)\s+([\d.]+)(?:deg)?(?:\s*\/\s*([\d.]+%?))?\s*\)$/i);
  if (!match) return trimmed;

  const l = match[1].endsWith('%') ? Number(match[1].slice(0, -1)) / 100 : Number(match[1]);
  const c = Number(match[2]);
  const h = Number(match[3]) * Math.PI / 180;
  const alphaRaw = match[4];
  const alpha = alphaRaw
    ? alphaRaw.endsWith('%')
      ? Number(alphaRaw.slice(0, -1)) / 100
      : Number(alphaRaw)
    : 1;

  const a = c * Math.cos(h);
  const b = c * Math.sin(h);
  const lPrime = l + 0.3963377774 * a + 0.2158037573 * b;
  const mPrime = l - 0.1055613458 * a - 0.0638541728 * b;
  const sPrime = l - 0.0894841775 * a - 1.2914855480 * b;
  const l3 = lPrime ** 3;
  const m3 = mPrime ** 3;
  const s3 = sPrime ** 3;
  const linearR = 4.0767416621 * l3 - 3.3077115913 * m3 + 0.2309699292 * s3;
  const linearG = -1.2684380046 * l3 + 2.6097574011 * m3 - 0.3413193965 * s3;
  const linearB = -0.0041960863 * l3 - 0.7034186147 * m3 + 1.7076147010 * s3;
  const toSrgb = (value: number) => {
    const encoded = value <= 0.0031308 ? 12.92 * value : 1.055 * (value ** (1 / 2.4)) - 0.055;
    return Math.round(Math.min(1, Math.max(0, encoded)) * 255);
  };
  const r = toSrgb(linearR);
  const g = toSrgb(linearG);
  const blue = toSrgb(linearB);
  const safeAlpha = Math.min(1, Math.max(0, Number.isFinite(alpha) ? alpha : 1));

  return safeAlpha < 1 ? `rgba(${r}, ${g}, ${blue}, ${safeAlpha})` : `rgb(${r}, ${g}, ${blue})`;
}

function readCurrentShareTheme(mode: 'light' | 'dark', scheme: ColorScheme): ShareThemeSnapshot {
  const styles = getComputedStyle(document.documentElement);
  const cssVar = (name: string, fallback: string) => resolveCssColor(styles.getPropertyValue(name).trim(), fallback);

  return {
    mode,
    scheme,
    colors: {
      bg: cssVar('--bg', mode === 'dark' ? '#172033' : '#f7faf7'),
      surface: cssVar('--surface', mode === 'dark' ? '#1f2937' : '#ffffff'),
      surfaceAlt: cssVar('--surface-alt', mode === 'dark' ? '#263446' : '#eef5f1'),
      cardBg: cssVar('--card-bg', mode === 'dark' ? '#1f2937' : '#ffffff'),
      readingBg: cssVar('--reading-bg', mode === 'dark' ? '#182333' : '#ffffff'),
      fgTitle: cssVar('--fg-title', mode === 'dark' ? '#f8fafc' : '#111827'),
      fg: cssVar('--fg', mode === 'dark' ? '#e5e7eb' : '#1f2937'),
      muted: cssVar('--muted', mode === 'dark' ? '#a8b3c2' : '#667085'),
      border: cssVar('--border', mode === 'dark' ? '#475569' : '#d0d7de'),
      glassBorder: cssVar('--glass-border', mode === 'dark' ? 'rgba(255, 255, 255, 0.24)' : 'rgba(255, 255, 255, 0.72)'),
      accent: cssVar('--accent', mode === 'dark' ? '#5eead4' : '#14b8a6'),
      accentAlt: cssVar('--accent-alt', mode === 'dark' ? '#a78bfa' : '#8b5cf6'),
    },
  };
}

const deleteConfirmCopy: Record<DeleteConfirmMode, {
  title: string;
  body: string;
  note: string;
  confirmLabel: string;
  loadingLabel: string;
  menuLabel: string;
  pendingLabel: string;
  successLabel: string;
  failureLabel: string;
}> = {
  'archive-record': {
    title: '删除归档记录',
    body: '这会删除 article_metadata 里的归档状态、收藏状态、AI 摘要、标签、封面和正文缓存。',
    note: '原始 articles 表中的文章仍会保留，但已从你的所有列表中移除（重启不会恢复）；如需彻底清除原文，请使用“彻底删除文章”。',
    confirmLabel: '删除归档记录',
    loadingLabel: '删除中…',
    menuLabel: '删除归档记录',
    pendingLabel: '正在删除…',
    successLabel: '已删除归档记录',
    failureLabel: '删除归档记录失败',
  },
  'favorite-record': {
    title: '删除收藏记录',
    body: '这只会取消收藏状态，保留原始文章、正文和归档状态。',
    note: '如果这篇文章没有归档，它会回到收件箱；如果已经归档，它仍会留在归档列表。',
    confirmLabel: '删除收藏记录',
    loadingLabel: '删除中…',
    menuLabel: '删除收藏记录',
    pendingLabel: '正在删除…',
    successLabel: '已删除收藏记录',
    failureLabel: '删除收藏记录失败',
  },
  permanent: {
    title: '彻底删除文章',
    body: '这会同时删除 article_metadata 和 articles 两张表中的数据。',
    note: '原始文章、链接、正文和所有平台记录都会消失，此操作不可撤销，请确认已经不再需要这篇文章。',
    confirmLabel: '彻底删除',
    loadingLabel: '彻底删除中…',
    menuLabel: '彻底删除文章',
    pendingLabel: '正在彻底删除…',
    successLabel: '文章已彻底删除',
    failureLabel: '彻底删除失败',
  },
};

function getArticleViewFromPath(path: string): ArticleView {
  if (path.includes('/inbox')) return 'inbox';
  if (path.includes('/favorites')) return 'favorites';
  return 'archive';
}

function getCurrentArticleView(): ArticleView {
  if (typeof window === 'undefined') return 'archive';
  return getArticleViewFromPath(window.location.pathname);
}

function buildArticleShareUrl(article: any, scrollPosition: number, theme: ShareThemeSnapshot) {
  const currentPath = window.location.pathname;
  const viewPath = currentPath.includes('/archive')
    ? '/archive'
    : currentPath.includes('/favorites')
      ? '/favorites'
      : currentPath.includes('/inbox')
        ? '/inbox'
        : article.isArchived
          ? '/archive'
          : article.isFavorited
            ? '/favorites'
            : '/inbox';
  const url = new URL(viewPath, window.location.origin);
  url.searchParams.set('article', String(article.id));
  url.searchParams.set('scroll', String(Math.round(scrollPosition)));
  url.searchParams.set('theme', theme.mode);
  url.searchParams.set('scheme', theme.scheme);
  url.hash = 'reading-position';
  return url.toString();
}

function getSharePosterPalette(theme: ShareThemeSnapshot): SharePosterPalette {
  const dark = theme.mode === 'dark';
  const palettes: Record<ColorScheme, SharePosterPalette> = {
    wechat: dark ? {
      backgroundStops: [[0, '#15231d'], [0.55, '#203529'], [1, '#12201a']],
      title: '#f2fbf5',
      muted: 'rgba(226, 244, 234, 0.68)',
      body: '#e7f4ec',
      border: 'rgba(210, 239, 223, 0.24)',
      card: 'rgba(24, 42, 34, 0.88)',
      cardInner: '#172820',
      screenshotBackground: '#172820',
      accent: '#4fd184',
      qrDark: '#163323',
      qrLight: '#f4fff8',
      shadow: 'rgba(0, 0, 0, 0.32)',
      label: '微信绿意',
    } : {
      backgroundStops: [[0, '#f7f1e5'], [0.52, '#eef5f1'], [1, '#f3f7ed']],
      title: '#1f2933',
      muted: 'rgba(31, 41, 51, 0.58)',
      body: '#24352d',
      border: '#dbe7df',
      card: '#ffffff',
      cardInner: '#ffffff',
      screenshotBackground: '#ffffff',
      accent: '#338a55',
      qrDark: '#1f2933',
      qrLight: '#ffffff',
      shadow: 'rgba(31, 41, 51, 0.16)',
      label: '微信绿意',
    },
    glass: dark ? {
      backgroundStops: [[0, '#111827'], [0.5, '#223144'], [1, '#151b2a']],
      aurora: [{ x: 160, y: 160, radius: 360, color: 'rgba(125, 211, 252, 0.22)' }],
      title: '#f8fbff',
      muted: 'rgba(226, 232, 240, 0.68)',
      body: '#e7eef8',
      border: 'rgba(255, 255, 255, 0.22)',
      card: 'rgba(255, 255, 255, 0.12)',
      cardInner: 'rgba(20, 30, 44, 0.78)',
      screenshotBackground: '#172033',
      accent: '#93c5fd',
      qrDark: '#172033',
      qrLight: '#ffffff',
      shadow: 'rgba(0, 0, 0, 0.34)',
      label: '玻璃拟态',
    } : {
      backgroundStops: [[0, '#f8fbff'], [0.52, '#edf6ff'], [1, '#f6f2ff']],
      aurora: [{ x: 180, y: 150, radius: 360, color: 'rgba(147, 197, 253, 0.28)' }],
      title: '#162033',
      muted: 'rgba(22, 32, 51, 0.58)',
      body: '#243248',
      border: 'rgba(140, 156, 180, 0.42)',
      card: 'rgba(255, 255, 255, 0.72)',
      cardInner: '#ffffff',
      screenshotBackground: '#ffffff',
      accent: '#3b82f6',
      qrDark: '#172033',
      qrLight: '#ffffff',
      shadow: 'rgba(39, 71, 112, 0.16)',
      label: '玻璃拟态',
    },
    aurora: dark ? {
      backgroundStops: [[0, '#17233f'], [0.38, '#1f3e49'], [0.72, '#2a2447'], [1, '#17253b']],
      aurora: [
        { x: 150, y: 190, radius: 420, color: 'rgba(45, 212, 191, 0.32)' },
        { x: 940, y: 210, radius: 420, color: 'rgba(196, 181, 253, 0.30)' },
        { x: 680, y: 900, radius: 520, color: 'rgba(96, 165, 250, 0.22)' },
      ],
      title: '#f8fbff',
      muted: 'rgba(229, 241, 250, 0.72)',
      body: '#eaf6fb',
      border: 'rgba(255, 255, 255, 0.28)',
      card: 'rgba(220, 245, 255, 0.16)',
      cardInner: 'rgba(28, 49, 62, 0.78)',
      screenshotBackground: '#1e3440',
      accent: '#5eead4',
      qrDark: '#17323b',
      qrLight: '#f8feff',
      shadow: 'rgba(7, 20, 35, 0.34)',
      label: '极光夜色',
    } : {
      backgroundStops: [[0, '#edf5ff'], [0.36, '#e9fbf7'], [0.72, '#f4efff'], [1, '#eef8f5']],
      aurora: [
        { x: 130, y: 160, radius: 420, color: 'rgba(45, 212, 191, 0.28)' },
        { x: 960, y: 230, radius: 420, color: 'rgba(196, 181, 253, 0.30)' },
      ],
      title: '#10222f',
      muted: 'rgba(16, 34, 47, 0.58)',
      body: '#233a44',
      border: 'rgba(255, 255, 255, 0.78)',
      card: 'rgba(255, 255, 255, 0.66)',
      cardInner: '#f9fffd',
      screenshotBackground: '#f9fffd',
      accent: '#14b8a6',
      qrDark: '#10222f',
      qrLight: '#ffffff',
      shadow: 'rgba(24, 62, 86, 0.16)',
      label: '极光晨雾',
    },
    magazine: dark ? {
      backgroundStops: [[0, '#171717'], [0.55, '#27211d'], [1, '#141414']],
      title: '#faf7f0',
      muted: 'rgba(244, 235, 220, 0.66)',
      body: '#f1e8da',
      border: 'rgba(238, 224, 200, 0.25)',
      card: '#24211d',
      cardInner: '#1e1c19',
      screenshotBackground: '#1e1c19',
      accent: '#d6a85d',
      qrDark: '#211d18',
      qrLight: '#fffaf0',
      shadow: 'rgba(0, 0, 0, 0.38)',
      label: '杂志纸感',
    } : {
      backgroundStops: [[0, '#fbf7ed'], [0.55, '#f3eadb'], [1, '#fffaf0']],
      title: '#241f18',
      muted: 'rgba(36, 31, 24, 0.58)',
      body: '#342a1f',
      border: '#ded0b8',
      card: '#fffaf0',
      cardInner: '#fffdf7',
      screenshotBackground: '#fffdf7',
      accent: '#a46a2a',
      qrDark: '#241f18',
      qrLight: '#fffaf0',
      shadow: 'rgba(75, 55, 35, 0.16)',
      label: '杂志纸感',
    },
    xianxia: dark ? {
      backgroundStops: [[0, '#071916'], [0.52, '#102b27'], [1, '#071312']],
      aurora: [{ x: 900, y: 170, radius: 420, color: 'rgba(126, 211, 190, 0.18)' }],
      title: '#f4fff9',
      muted: 'rgba(218, 239, 231, 0.68)',
      body: '#d9eee6',
      border: 'rgba(174, 219, 202, 0.26)',
      card: '#10231f',
      cardInner: '#0b1b18',
      screenshotBackground: '#0b1b18',
      accent: '#9edeca',
      qrDark: '#071916',
      qrLight: '#f3fff9',
      shadow: 'rgba(0, 0, 0, 0.34)',
      label: '仙府玉简',
    } : {
      backgroundStops: [[0, '#f7fffb'], [0.52, '#e9f6f0'], [1, '#f8fbf4']],
      aurora: [{ x: 920, y: 180, radius: 420, color: 'rgba(97, 171, 151, 0.18)' }],
      title: '#19322f',
      muted: 'rgba(25, 50, 47, 0.58)',
      body: '#274541',
      border: '#c9ddd5',
      card: '#fbfffb',
      cardInner: '#ffffff',
      screenshotBackground: '#ffffff',
      accent: '#2f8b7b',
      qrDark: '#19322f',
      qrLight: '#f7fffb',
      shadow: 'rgba(35, 78, 70, 0.16)',
      label: '仙府玉简',
    },
  };

  const palette = palettes[theme.scheme];
  if (!theme.colors) return palette;

  const { colors } = theme;
  return {
    ...palette,
    backgroundStops: [
      [0, colors.bg],
      [0.48, colors.surfaceAlt],
      [1, colors.surface],
    ],
    aurora: [
      { x: 150, y: 190, radius: 420, color: colorWithAlpha(colors.accent, dark ? 0.26 : 0.20) },
      { x: 930, y: 220, radius: 420, color: colorWithAlpha(colors.accentAlt, dark ? 0.24 : 0.18) },
    ],
    title: colors.fgTitle,
    muted: colorWithAlpha(colors.muted, dark ? 0.78 : 0.64),
    body: colors.fg,
    border: colors.glassBorder || colors.border,
    card: colorWithAlpha(colors.cardBg, dark ? 0.86 : 0.78),
    cardInner: colors.readingBg,
    screenshotBackground: colors.readingBg,
    accent: colors.accent,
    qrDark: dark ? '#111827' : toHexColor(colors.fgTitle, '#111827'),
    qrLight: dark ? '#f8fafc' : toHexColor(colors.surface, '#ffffff'),
    shadow: dark ? 'rgba(0, 0, 0, 0.34)' : colorWithAlpha(colors.fgTitle, 0.14),
  };
}

function toHexColor(color: string, fallback: string) {
  const normalized = normalizeCanvasColor(color);
  const match = normalized.match(/rgba?\(([^)]+)\)/);
  if (!match) return normalized.startsWith('#') ? normalized : fallback;

  const [r, g, b] = match[1].split(',').slice(0, 3).map((part) => Number(part.trim()));
  if (![r, g, b].every(Number.isFinite)) return fallback;
  const hex = (value: number) => Math.round(Math.min(255, Math.max(0, value))).toString(16).padStart(2, '0');
  return `#${hex(r)}${hex(g)}${hex(b)}`;
}

function colorWithAlpha(color: string, alpha: number) {
  const probe = document.createElement('span');
  probe.style.position = 'fixed';
  probe.style.left = '-10000px';
  probe.style.top = '0';
  probe.style.color = color;
  document.body.appendChild(probe);
  const resolved = getComputedStyle(probe).color;
  probe.remove();

  const match = resolved.match(/rgba?\(([^)]+)\)/);
  if (!match) return color;
  const [r, g, b] = match[1].split(',').slice(0, 3).map((part) => Number(part.trim()));
  if (![r, g, b].every(Number.isFinite)) return color;
  return `rgba(${r}, ${g}, ${b}, ${alpha})`;
}

async function tryCopyText(text: string) {
  try {
    await navigator.clipboard.writeText(text);
    return true;
  } catch (error) {
    console.warn('Clipboard write failed', error);
    return false;
  }
}

function drawRoundRect(ctx: CanvasRenderingContext2D, x: number, y: number, width: number, height: number, radius: number) {
  const safeRadius = Math.min(radius, width / 2, height / 2);
  ctx.beginPath();
  ctx.moveTo(x + safeRadius, y);
  ctx.arcTo(x + width, y, x + width, y + height, safeRadius);
  ctx.arcTo(x + width, y + height, x, y + height, safeRadius);
  ctx.arcTo(x, y + height, x, y, safeRadius);
  ctx.arcTo(x, y, x + width, y, safeRadius);
  ctx.closePath();
}

function loadCanvasImage(src: string, timeoutMs = 6000) {
  return new Promise<HTMLImageElement>((resolve, reject) => {
    const image = new Image();
    image.crossOrigin = 'anonymous';
    let settled = false;
    const timeoutId = setTimeout(() => {
      if (settled) return;
      settled = true;
      reject(new Error(`Image load timed out: ${src}`));
    }, timeoutMs);
    image.onload = () => {
      if (settled) return;
      settled = true;
      clearTimeout(timeoutId);
      resolve(image);
    };
    image.onerror = () => {
      if (settled) return;
      settled = true;
      clearTimeout(timeoutId);
      reject(new Error(`Image load failed: ${src}`));
    };
    image.src = src;
  });
}

function getProxiedImageUrl(src: string) {
  if (!src || src.startsWith('data:') || src.startsWith('blob:')) return src;

  try {
    const url = new URL(src, window.location.origin);
    if (url.origin === window.location.origin) return url.toString();
    const requestedWidth = Math.min(Math.max(Math.ceil(window.innerWidth * (window.devicePixelRatio || 1)), 640), 1920);
    const allowedWidths = [640, 750, 828, 1080, 1200, 1920, 2048, 3840];
    const width = allowedWidths.find((value) => value >= requestedWidth) ?? 1920;
    return `${window.location.origin}/_next/image?url=${encodeURIComponent(url.toString())}&w=${width}&q=85`;
  } catch {
    return src;
  }
}

function getPosterFontFamily(scheme: ColorScheme) {
  if (scheme === 'magazine') return '"Iowan Old Style", "Newsreader", Georgia, "Times New Roman", serif';
  if (scheme === 'xianxia') return '"PingFang SC", "Songti SC", "Microsoft YaHei", sans-serif';
  return '-apple-system, BlinkMacSystemFont, "SF Pro Display", "Segoe UI", "PingFang SC", sans-serif';
}

function wrapCanvasText(ctx: CanvasRenderingContext2D, text: string, maxWidth: number) {
  const chars = Array.from(text);
  const lines: string[] = [];
  let line = '';

  for (const char of chars) {
    const nextLine = `${line}${char}`;
    if (line && ctx.measureText(nextLine).width > maxWidth) {
      lines.push(line);
      line = char;
    } else {
      line = nextLine;
    }
  }

  if (line) lines.push(line);
  return lines;
}

function drawWrappedText({
  ctx,
  text,
  x,
  y,
  maxWidth,
  lineHeight,
  maxLines,
}: {
  ctx: CanvasRenderingContext2D;
  text: string;
  x: number;
  y: number;
  maxWidth: number;
  lineHeight: number;
  maxLines: number;
}) {
  const lines = wrapCanvasText(ctx, text, maxWidth).slice(0, maxLines);
  if (lines.length === maxLines && wrapCanvasText(ctx, text, maxWidth).length > maxLines) {
    let lastLine = lines[maxLines - 1];
    while (lastLine && ctx.measureText(`${lastLine}...`).width > maxWidth) {
      lastLine = lastLine.slice(0, -1);
    }
    lines[maxLines - 1] = `${lastLine}...`;
  }

  lines.forEach((line, index) => {
    ctx.fillText(line, x, y + index * lineHeight);
  });

  return lines.length * lineHeight;
}

function getTextFromHtml(html: string) {
  const container = document.createElement('div');
  container.innerHTML = html;
  return Array.from(container.querySelectorAll('p, div, li'))
    .map((element) => element.textContent?.replace(/\s+/g, ' ').trim() || '')
    .filter((text) => text.length > 12)
    .join('\n');
}

function getImagesFromHtml(html: string) {
  const container = document.createElement('div');
  container.innerHTML = html;
  return Array.from(container.querySelectorAll<HTMLImageElement>('img'))
    .map((image) => (
      image.getAttribute('src')
      || image.getAttribute('data-src')
      || image.getAttribute('data-original')
      || image.getAttribute('data-lazy-src')
      || image.getAttribute('data-actualsrc')
      || image.getAttribute('data-url')
      || ''
    ))
    .filter(Boolean)
    .slice(0, 4);
}

function getArticleCoverImageUrl(article: any) {
  const directCover = article?.coverImage
    || article?.cover_image
    || article?.imageUrl
    || article?.image_url
    || article?.thumbnail
    || article?.thumb
    || article?.ogImage
    || article?.og_image
    || null;
  if (directCover) return String(directCover);
  return getImagesFromHtml(article?.contentHtml || '')[0] || null;
}

function getShareSelectionSubject(panel: HTMLDivElement): Extract<SharePosterSubject, { kind: 'selection' }> | null {
  const selection = window.getSelection();
  if (!selection || selection.isCollapsed || selection.rangeCount === 0) return null;

  const sourceRoot = panel.querySelector<HTMLElement>('.article-body, .article-content-wrap') ?? panel;
  const range = selection.getRangeAt(0);
  const containsNode = (node: Node | null) => Boolean(node && sourceRoot.contains(node.nodeType === Node.ELEMENT_NODE ? node as Element : node.parentElement));
  if (!containsNode(selection.anchorNode) && !containsNode(selection.focusNode) && !sourceRoot.contains(range.commonAncestorContainer)) return null;

  const selectedText = selection.toString().replace(/\s+/g, ' ').trim();
  if (!selectedText) return null;
  const selectedFragment = document.createElement('div');
  selectedFragment.appendChild(range.cloneContents());
  const paragraphTexts = Array.from(selectedFragment.querySelectorAll('p, li, blockquote, h1, h2, h3, h4'))
    .map((element) => element.textContent?.replace(/\s+/g, ' ').trim() || '')
    .filter(Boolean);
  const paragraphs = paragraphTexts.length > 0
    ? paragraphTexts
    : selection.toString()
        .split(/\n+/)
        .map((text) => text.replace(/\s+/g, ' ').trim())
        .filter(Boolean);

  const contextElement = (
    range.commonAncestorContainer.nodeType === Node.ELEMENT_NODE
      ? range.commonAncestorContainer as Element
      : range.commonAncestorContainer.parentElement
  )?.closest('p, li, blockquote, section, article, div') as HTMLElement | null;
  const contextText = (contextElement && sourceRoot.contains(contextElement) ? contextElement.textContent : sourceRoot.textContent)
    ?.replace(/\s+/g, ' ')
    .trim() || '';
  const selectedIndex = contextText.indexOf(selectedText);
  const beforeText = selectedIndex >= 0
    ? contextText.slice(Math.max(0, selectedIndex - 150), selectedIndex).trim()
    : '';
  const afterText = selectedIndex >= 0
    ? contextText.slice(selectedIndex + selectedText.length, selectedIndex + selectedText.length + 150).trim()
    : '';

  return {
    kind: 'selection',
    text: selectedText,
    paragraphs: paragraphs.length > 0 ? paragraphs : [selectedText],
    beforeText,
    afterText,
  };
}

function drawCoverImage(ctx: CanvasRenderingContext2D, image: HTMLImageElement, x: number, y: number, width: number, height: number, radius: number) {
  const ratio = Math.min(width / image.naturalWidth, height / image.naturalHeight);
  const drawWidth = image.naturalWidth * ratio;
  const drawHeight = image.naturalHeight * ratio;
  const drawX = x + (width - drawWidth) / 2;
  const drawY = y + (height - drawHeight) / 2;

  ctx.save();
  drawRoundRect(ctx, x, y, width, height, radius);
  ctx.clip();
  ctx.fillStyle = 'rgba(255, 255, 255, 0.22)';
  ctx.fillRect(x, y, width, height);
  ctx.drawImage(image, drawX, drawY, drawWidth, drawHeight);
  ctx.restore();
}

async function createSelectionShareScreenshot(subject: Extract<SharePosterSubject, { kind: 'selection' }>, article: any, palette: SharePosterPalette, scheme: ColorScheme, width: number) {
  const canvas = document.createElement('canvas');
  const ctx = canvas.getContext('2d');
  if (!ctx) throw new Error('Canvas context unavailable');

  const padding = 54;
  const maxTextWidth = width - padding * 2;
  const fontFamily = getPosterFontFamily(scheme);
  const contextLineHeight = 48;
  const selectedLineHeight = 58;
  const paragraphGap = 26;

  ctx.font = `400 32px ${fontFamily}`;
  const beforeLines = wrapCanvasText(ctx, subject.beforeText, maxTextWidth).slice(-2);
  const afterLines = wrapCanvasText(ctx, subject.afterText, maxTextWidth).slice(0, 2);
  ctx.font = `400 40px ${fontFamily}`;
  const selectedParagraphLines = (subject.paragraphs.length ? subject.paragraphs : [subject.text])
    .map((paragraph) => wrapCanvasText(ctx, paragraph, maxTextWidth))
    .filter((lines) => lines.length > 0);
  const selectedLineCount = selectedParagraphLines.reduce((total, lines) => total + lines.length, 0);
  const selectedParagraphGapTotal = Math.max(0, selectedParagraphLines.length - 1) * paragraphGap;

  const textGap = 34;
  const bodyHeight = beforeLines.length * contextLineHeight
    + (beforeLines.length ? textGap : 0)
    + selectedLineCount * selectedLineHeight
    + selectedParagraphGapTotal
    + (afterLines.length ? textGap : 0)
    + afterLines.length * contextLineHeight;
  const height = Math.max(460, padding * 2 + bodyHeight + 42);
  canvas.width = width;
  canvas.height = height;

  ctx.clearRect(0, 0, width, height);
  ctx.fillStyle = palette.cardInner;
  drawRoundRect(ctx, 0, 0, width, height, 28);
  ctx.fill();
  ctx.lineWidth = 1.5;
  ctx.strokeStyle = palette.border;
  ctx.stroke();

  let cursorY = padding + 52;

  ctx.font = `400 32px ${fontFamily}`;
  beforeLines.forEach((line, index) => {
    const opacity = beforeLines.length === 1 ? 0.34 : (index === beforeLines.length - 1 ? 0.42 : 0.16);
    ctx.fillStyle = colorWithAlpha(palette.body, opacity);
    ctx.fillText(line, padding, cursorY);
    cursorY += contextLineHeight;
  });
  if (beforeLines.length) cursorY += textGap;

  ctx.fillStyle = palette.body;
  ctx.font = `400 40px ${fontFamily}`;
  selectedParagraphLines.forEach((lines, paragraphIndex) => {
    lines.forEach((line) => {
      ctx.fillText(line, padding, cursorY);
      cursorY += selectedLineHeight;
    });
    if (paragraphIndex < selectedParagraphLines.length - 1) cursorY += paragraphGap;
  });
  if (afterLines.length) cursorY += textGap;

  ctx.font = `400 32px ${fontFamily}`;
  afterLines.forEach((line, index) => {
    const opacity = afterLines.length === 1 ? 0.34 : (index === 0 ? 0.42 : 0.16);
    ctx.fillStyle = colorWithAlpha(palette.body, opacity);
    ctx.fillText(line, padding, cursorY);
    cursorY += contextLineHeight;
  });

  ctx.fillStyle = palette.muted;
  ctx.font = `400 22px ${fontFamily}`;
  const source = String(article?.source || article?.author || '乾坤戒');
  ctx.fillText(source, padding, height - 42, width - padding * 2);

  return canvas;
}

async function createCoverShareScreenshot(article: any, palette: SharePosterPalette, scheme: ColorScheme, width: number) {
  const coverImageUrl = getArticleCoverImageUrl(article);
  if (coverImageUrl) {
    try {
      const image = await loadCanvasImage(getProxiedImageUrl(coverImageUrl), 7000);
      const height = Math.max(1, Math.round(width * (image.naturalHeight / image.naturalWidth)));
      const canvas = document.createElement('canvas');
      canvas.width = width;
      canvas.height = height;
      const ctx = canvas.getContext('2d');
      if (!ctx) throw new Error('Canvas context unavailable');
      ctx.clearRect(0, 0, width, height);
      drawCoverImage(ctx, image, 0, 0, width, height, 28);
      return canvas;
    } catch (error) {
      console.warn('Share poster cover image failed, using text card', error);
    }
  }

  const canvas = document.createElement('canvas');
  const height = 608;
  canvas.width = width;
  canvas.height = height;
  const ctx = canvas.getContext('2d');
  if (!ctx) throw new Error('Canvas context unavailable');

  ctx.clearRect(0, 0, width, height);
  ctx.fillStyle = palette.cardInner;
  drawRoundRect(ctx, 0, 0, width, height, 28);
  ctx.fill();
  ctx.lineWidth = 1.5;
  ctx.strokeStyle = palette.border;
  ctx.stroke();

  const fontFamily = getPosterFontFamily(scheme);
  const text = article?.aiSummary || article?.summary || getTextFromHtml(article?.contentHtml || '') || article?.title || '';
  const padding = 54;
  ctx.fillStyle = palette.accent;
  ctx.font = `700 28px ${fontFamily}`;
  ctx.fillText('文章封面', padding, padding + 6);
  ctx.fillStyle = palette.body;
  ctx.font = `500 34px ${fontFamily}`;
  drawWrappedText({
    ctx,
    text,
    x: padding,
    y: padding + 86,
    maxWidth: width - padding * 2,
    lineHeight: 52,
    maxLines: 7,
  });

  return canvas;
}

async function createShareSubjectScreenshot(subject: SharePosterSubject, article: any, palette: SharePosterPalette, scheme: ColorScheme, width: number) {
  if (subject.kind === 'selection') {
    return createSelectionShareScreenshot(subject, article, palette, scheme, width);
  }
  return createCoverShareScreenshot({ ...article, coverImage: subject.imageUrl || article?.coverImage }, palette, scheme, width);
}

async function createSharePoster({
  article,
  shareUrl,
  theme,
  subject,
}: {
  article: any;
  shareUrl: string;
  theme: ShareThemeSnapshot;
  subject: SharePosterSubject;
}) {
  const palette = getSharePosterPalette(theme);
  const screenshot = await createShareSubjectScreenshot(subject, article, palette, theme.scheme, 928);

  const qrDataUrl = await QRCode.toDataURL(shareUrl, {
    width: 220,
    margin: 1,
    color: {
      dark: palette.qrDark,
      light: palette.qrLight,
    },
  });
  const qrImage = await loadCanvasImage(qrDataUrl);

  const posterWidth = 1080;
  const padding = 76;
  const titleFontSize = 46;
  const titleLineHeight = 60;
  const titleText = String(article.title || '未命名文章');
  const titleFont = `${theme.scheme === 'magazine' ? '700' : '680'} ${titleFontSize}px ${getPosterFontFamily(theme.scheme)}`;
  const screenshotWidth = posterWidth - padding * 2;
  const screenshotInset = 0;
  const screenshotContentWidth = screenshotWidth;
  const screenshotScaledHeight = Math.round(screenshot.height * (screenshotContentWidth / screenshot.width));
  const qrSize = 168;
  const footerHeight = 206;
  const measureCanvas = document.createElement('canvas');
  const measureCtx = measureCanvas.getContext('2d');
  if (!measureCtx) throw new Error('Canvas context unavailable');
  measureCtx.font = titleFont;
  const titleLineCount = Math.min(wrapCanvasText(measureCtx, titleText, posterWidth - padding * 2).length || 1, 2);
  const titleVisualHeight = titleFontSize + (titleLineCount - 1) * titleLineHeight;
  const titleBaseline = padding + titleFontSize;
  const screenshotTop = padding + titleVisualHeight + padding;
  const screenshotFooterGap = padding;
  const posterHeight = screenshotTop + screenshotScaledHeight + screenshotFooterGap + footerHeight + padding;

  const canvas = document.createElement('canvas');
  canvas.width = posterWidth;
  canvas.height = posterHeight;
  const ctx = canvas.getContext('2d');
  if (!ctx) throw new Error('Canvas context unavailable');

  const gradient = ctx.createLinearGradient(0, 0, posterWidth, posterHeight);
  palette.backgroundStops.forEach(([stop, color]) => gradient.addColorStop(stop, color));
  ctx.fillStyle = gradient;
  ctx.fillRect(0, 0, posterWidth, posterHeight);

  palette.aurora?.forEach((spot) => {
    const glow = ctx.createRadialGradient(spot.x, spot.y, 0, spot.x, spot.y, spot.radius);
    glow.addColorStop(0, spot.color);
    glow.addColorStop(1, 'rgba(255, 255, 255, 0)');
    ctx.fillStyle = glow;
    ctx.fillRect(0, 0, posterWidth, posterHeight);
  });

  ctx.fillStyle = palette.title;
  ctx.font = titleFont;
  drawWrappedText({
    ctx,
    text: titleText,
    x: padding,
    y: titleBaseline,
    maxWidth: posterWidth - padding * 2,
    lineHeight: titleLineHeight,
    maxLines: 2,
  });

  ctx.save();
  ctx.shadowColor = palette.shadow;
  ctx.shadowBlur = 28;
  ctx.shadowOffsetY = 16;
  drawRoundRect(ctx, padding, screenshotTop, screenshotWidth, screenshotScaledHeight, 24);
  ctx.fillStyle = palette.card;
  ctx.fill();
  ctx.lineWidth = 1.5;
  ctx.strokeStyle = palette.border;
  ctx.stroke();
  ctx.clip();
  ctx.drawImage(screenshot, padding + screenshotInset, screenshotTop, screenshotContentWidth, screenshotScaledHeight);
  ctx.restore();

  const footerTop = screenshotTop + screenshotScaledHeight + screenshotFooterGap;
  ctx.save();
  ctx.shadowColor = palette.shadow;
  ctx.shadowBlur = 22;
  ctx.shadowOffsetY = 10;
  drawRoundRect(ctx, padding, footerTop, screenshotWidth, 206, 28);
  ctx.fillStyle = palette.card;
  ctx.fill();
  ctx.lineWidth = 1.5;
  ctx.strokeStyle = palette.border;
  ctx.stroke();
  ctx.restore();

  const footerPaddingX = 34;
  const footerTextX = padding + footerPaddingX;
  const footerTextY = footerTop + 50;
  ctx.fillStyle = palette.title;
  ctx.font = `680 32px ${getPosterFontFamily(theme.scheme)}`;
  ctx.fillText('乾坤戒', footerTextX, footerTextY);

  ctx.fillStyle = palette.muted;
  ctx.font = `400 23px ${getPosterFontFamily(theme.scheme)}`;
  ctx.fillText('扫码跳转到这篇文章的当前位置', footerTextX, footerTextY + 42);

  ctx.fillStyle = palette.body;
  ctx.font = `520 25px ${getPosterFontFamily(theme.scheme)}`;
  const source = String(article.source || article.author || '未知来源');
  const clippedSource = source.length > 24 ? `${source.slice(0, 24)}...` : source;
  ctx.fillText(clippedSource, footerTextX, footerTextY + 94, screenshotWidth - qrSize - footerPaddingX * 3);

  const qrX = posterWidth - padding - footerPaddingX - qrSize;
  const qrY = footerTop + 19;
  ctx.save();
  ctx.shadowColor = palette.shadow;
  ctx.shadowBlur = 16;
  ctx.shadowOffsetY = 7;
  drawRoundRect(ctx, qrX - 12, qrY - 12, qrSize + 24, qrSize + 24, 22);
  ctx.fillStyle = palette.qrLight;
  ctx.fill();
  ctx.lineWidth = 1.5;
  ctx.strokeStyle = palette.border;
  ctx.stroke();
  ctx.restore();
  ctx.drawImage(qrImage, qrX, qrY, qrSize, qrSize);

  const blob = await new Promise<Blob>((resolve, reject) => {
    canvas.toBlob((result) => {
      if (result) resolve(result);
      else reject(new Error('Poster export failed'));
    }, 'image/png', 0.96);
  });

  return {
    blob,
    imageUrl: URL.createObjectURL(blob),
  };
}

function DeleteConfirmDialog({
  mode,
  articleTitle,
  loading,
  onCancel,
  onConfirm,
}: {
  mode: DeleteConfirmMode;
  articleTitle: string;
  loading: boolean;
  onCancel: () => void;
  onConfirm: () => void;
}) {
  const copy = deleteConfirmCopy[mode];

  useEffect(() => {
    const handler = (event: KeyboardEvent) => {
      if (event.key === 'Escape' && !loading) onCancel();
    };
    document.addEventListener('keydown', handler);
    return () => document.removeEventListener('keydown', handler);
  }, [loading, onCancel]);

  return createPortal(
    <div
      className="confirm-dialog-overlay"
      role="presentation"
      onClick={(event) => {
        if (event.target === event.currentTarget && !loading) onCancel();
      }}
    >
      <section
        className={`confirm-dialog-panel${mode === 'permanent' ? ' confirm-dialog-panel--permanent' : ''}`}
        role="dialog"
        aria-modal="true"
        aria-labelledby="delete-confirm-title"
        onClick={(event) => event.stopPropagation()}
      >
        <div className="confirm-dialog-icon confirm-dialog-icon--danger" aria-hidden="true">
          <ExclamationCircleOutlined />
        </div>
        <div className="confirm-dialog-content">
          <h2 id="delete-confirm-title" className="confirm-dialog-title">{copy.title}</h2>
          <p className="confirm-dialog-copy">
            确定要处理《{articleTitle}》吗？
          </p>
          <p className="confirm-dialog-copy">
            {copy.body}
          </p>
          <p className="confirm-dialog-note">
            {copy.note}
          </p>
        </div>
        <div className="confirm-dialog-actions">
          <button className="confirm-dialog-button confirm-dialog-button--secondary" type="button" onClick={onCancel} disabled={loading}>
            取消
          </button>
          <button className="confirm-dialog-button confirm-dialog-button--danger" type="button" onClick={onConfirm} disabled={loading}>
            {loading ? copy.loadingLabel : copy.confirmLabel}
          </button>
        </div>
      </section>
    </div>,
    document.body
  );
}

function SharePosterDialog({
  imageUrl,
  onClose,
  onDownload,
  onCopyLink,
  onSystemShare,
}: {
  imageUrl: string;
  onClose: () => void;
  onDownload: () => void;
  onCopyLink: () => void;
  onSystemShare: () => void;
}) {
  useEffect(() => {
    const handler = (event: KeyboardEvent) => {
      if (event.key === 'Escape') onClose();
    };
    document.addEventListener('keydown', handler);
    return () => document.removeEventListener('keydown', handler);
  }, [onClose]);

  return createPortal(
    <div
      className="share-poster-overlay"
      role="presentation"
      onClick={(event) => {
        if (event.target === event.currentTarget) onClose();
      }}
    >
      <section
        className="share-poster-panel"
        role="dialog"
        aria-modal="true"
        aria-labelledby="share-poster-title"
        onClick={(event) => event.stopPropagation()}
      >
        <div className="share-poster-header">
          <div>
            <h2 id="share-poster-title" className="share-poster-title">分享海报</h2>
          </div>
          <button className="share-poster-close" type="button" onClick={onClose} aria-label="关闭分享海报">
            <CloseOutlined />
          </button>
        </div>

        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img className="share-poster-preview" src={imageUrl} alt="文章分享海报预览" />

        <div className="share-poster-actions">
          <button className="share-poster-button share-poster-button--primary" type="button" onClick={onDownload}>
            保存图片
          </button>
          <button className="share-poster-button" type="button" onClick={onSystemShare}>
            系统分享
          </button>
          <button className="share-poster-button" type="button" onClick={onCopyLink}>
            复制链接
          </button>
        </div>
      </section>
    </div>,
    document.body
  );
}

// 详情内容组件
function DetailContent({
  article,
  fallbackArticle,
  readableContentHtml,
  coverImage,
  articleError,
  isLoading,
  onClose,
  onMutate,
  mutateArticle,
  showToast,
  isAuthenticated,
  userId,
  htmlVariant,
  refreshCounts,
  getScrollPosition,
  saveBookmark,
  onOpenImageGallery,
  contentRef,
}: {
  article: any;
  fallbackArticle: any;
  readableContentHtml: string;
  coverImage: string | null;
  articleError?: Error;
  isLoading: boolean;
  onClose: () => void;
  onMutate: (mutation?: ArticleListMutation) => void;
  mutateArticle: () => void;
  showToast: (msg: string) => void;
  isAuthenticated: boolean;
  userId?: number;
  htmlVariant: ArticleHtmlVariant;
  refreshCounts: () => void;
  getScrollPosition: () => number;
  saveBookmark: (bookmark: { view: 'inbox' | 'archive' | 'favorites'; articleId: number; scrollPosition: number; listScrollPosition?: number; articleTitle?: string; timestamp: number }) => void;
  onOpenImageGallery: (img: HTMLImageElement) => void;
  contentRef: RefObject<HTMLDivElement | null>;
}) {
 const { resolved, colorScheme } = useTheme();
 const { mutate: detailMutate } = useSWRConfig();
 const refreshCategoryCatalog = useRefreshCategoryCatalog();
 const categoryCatalog = useCategoryCatalog();
 const categoryRecents = useCategoryRecents(categoryCatalog.activeCategories, categoryCatalog.isReady);

  // 归档/收藏/删除成功后按用户命名空间失效正文缓存，避免下次打开读到旧状态
  function invalidateContentCache(articleId: number) {
    (['desktop', 'mobile'] as ArticleHtmlVariant[]).forEach((variant) => {
      void deleteCachedArticleContent(getArticleContentCacheKey(articleId, 'html', variant, userId));
    });
  }
  const isManualCapturedArticle = isSingleFileCaptureHtml(article?.contentHtml);
  const [moreOpen, setMoreOpen] = useState(false);
  const [summaryCollapsed, setSummaryCollapsed] = useState(false);
  const [pendingAction, setPendingAction] = useState<string | null>(null);
  const [deleteConfirmMode, setDeleteConfirmMode] = useState<DeleteConfirmMode | null>(null);
  const [deepAnalysisConfirmOpen, setDeepAnalysisConfirmOpen] = useState(false);
  const [deepAnalysisFailureOpen, setDeepAnalysisFailureOpen] = useState(false);
  const [sharePoster, setSharePoster] = useState<SharePosterState | null>(null);
  const [moveCategoryPickerOpen, setMoveCategoryPickerOpen] = useState(false);
  const [archiveCategoryAssignmentOpen, setArchiveCategoryAssignmentOpen] = useState(false);
  const [categoryReasonOpen, setCategoryReasonOpen] = useState(false);
  const [currentView, setCurrentView] = useState<ArticleView>('archive');
  const originalUrl = article?.originalUrl || fallbackArticle?.originalUrl || '';
  const canOpenOriginal = /^https?:\/\//i.test(originalUrl);
  const originalLinkStatus = articleError ? '原文链接暂时不可用' : '原文链接加载中';
  const sourceArticle = article || fallbackArticle;
  const sourceIcon = getArticleSourceIcon(sourceArticle);
  const SourceIcon = sourceIcon.Icon;
  const sourceText = getArticleSourceText(sourceArticle);
  const detailHeaderTime = formatArticleHeaderTime(getArticleDisplayTime(article));
  const detailHeaderLocation = String(
    article?.location
    || article?.publishLocation
    || article?.sourceLocation
    || article?.region
    || ''
  ).trim();
  const detailHeaderBadge = sourceIcon.kind === 'wechat' ? '公众号' : sourceIcon.label;
  const deepAnalysisTask = useDeepAnalysisTask(
    article?.id ?? null,
    article?.deepAnalysis?.status ?? null,
  );
  const previousDeepAnalysisStatus = useRef<string | null>(null);
  const deepAnalysisStatus = deepAnalysisTask.status ?? article?.deepAnalysis?.status ?? null;
  const deepAnalysisFailed = deepAnalysisStatus === 'failed';
  const deepAnalysisBusy = deepAnalysisTask.pending || deepAnalysisTask.submitting;
  const deepAnalysisSucceeded = deepAnalysisTask.summary?.hasDeepAnalysis === true
    || deepAnalysisStatus === 'succeeded';
  const deepAnalysisErrorMessage = deepAnalysisTask.summary?.errorMessage?.trim()
    || article?.deepAnalysis?.errorMessage?.trim()
    || '服务端未返回具体原因，可能是网络、AI 配置或任务执行异常。';

  useEffect(() => {
    if (deepAnalysisTask.error) showToast(deepAnalysisTask.error);
  }, [deepAnalysisTask.error, showToast]);

  useEffect(() => {
    const status = deepAnalysisTask.status;
    const previous = previousDeepAnalysisStatus.current;
    const wasRunning = previous === 'queued' || previous === 'running';
    const isTerminal = status === 'succeeded' || status === 'failed';
    if (wasRunning && isTerminal) {
      mutateArticle();
      onMutate();
    }
    previousDeepAnalysisStatus.current = status;
  }, [deepAnalysisTask.status, mutateArticle, onMutate]);
  useEffect(() => {
    return () => {
      if (sharePoster?.imageUrl) URL.revokeObjectURL(sharePoster.imageUrl);
    };
  }, [sharePoster?.imageUrl]);

  useEffect(() => {
    setCurrentView(getCurrentArticleView());
  }, []);

  // 保存书签
  const handleSaveBookmark = () => {
    if (!article) return;

    // 获取文章列表的滚动位置（main 元素的滚动）
    const mainElement = document.querySelector('main');
    const listScrollPosition = mainElement?.scrollTop || 0;

    saveBookmark({
      view: getCurrentArticleView(),
      articleId: article.id,
      scrollPosition: getScrollPosition(),
      listScrollPosition,
      articleTitle: article.title,
      timestamp: Date.now(),
    });
  };
  // 分享功能
  async function handleShare() {
    if (!article) return;
    const panel = contentRef.current;
    const shareTheme = readCurrentShareTheme(resolved, colorScheme);
    setPendingAction('share');
    let shareUrl: string;
    try {
      const published = article.isPublished && (article as any).publicUrl
        ? { publicUrl: (article as any).publicUrl as string }
        : await api.publish(article.id);
      shareUrl = new URL(published.publicUrl, window.location.origin).toString();
    } catch (error) {
      console.error('Publish before share failed:', error);
      setPendingAction(null);
      showToast('发布失败，未生成分享链接');
      return;
    }

    if (!panel) {
      const copied = await tryCopyText(shareUrl);
      showToast(copied ? '分享链接已复制' : '暂时无法复制链接，请稍后再试');
      return;
    }

    try {
      const articleForShare = { ...article, contentHtml: readableContentHtml || article.contentHtml };
      const selectionSubject = getShareSelectionSubject(panel);
      const subject: SharePosterSubject = selectionSubject
        ? selectionSubject
        : {
            kind: 'cover',
            imageUrl: getArticleCoverImageUrl(articleForShare),
          };
      const poster = await createSharePoster({
        article: articleForShare,
        shareUrl,
        theme: shareTheme,
        subject,
      });
      setSharePoster((current) => {
        if (current?.imageUrl) URL.revokeObjectURL(current.imageUrl);
        return {
          imageUrl: poster.imageUrl,
          blob: poster.blob,
          shareUrl,
        };
      });
      showToast('分享海报已生成');
    } catch (error) {
      console.error(error);
      const copied = await tryCopyText(shareUrl);
      showToast(copied ? '生成海报失败，分享链接已复制' : '生成海报失败，且当前浏览器不允许复制链接');
    } finally {
      setPendingAction(null);
    }
  }

  async function handleSystemSharePoster() {
    if (!article || !sharePoster) return;
    const file = new File([sharePoster.blob], `storing-${article.id}-share.png`, { type: 'image/png' });

    if (navigator.canShare?.({ files: [file] }) && navigator.share) {
      try {
        await navigator.share({
          title: article.title,
          text: '扫码跳转到这篇文章的当前位置',
          url: sharePoster.shareUrl,
          files: [file],
        });
      } catch (error) {
        if ((error as DOMException)?.name !== 'AbortError') {
          const copied = await tryCopyText(sharePoster.shareUrl);
          showToast(copied ? '系统分享失败，链接已复制' : '系统分享失败，且当前浏览器不允许复制链接');
        }
      }
    } else {
      const copied = await tryCopyText(sharePoster.shareUrl);
      showToast(copied ? '当前浏览器不支持图片分享，链接已复制' : '当前浏览器不支持图片分享，也暂时不允许复制链接');
    }
  }

  async function handleCopyShareUrl() {
    if (!sharePoster) return;
    const copied = await tryCopyText(sharePoster.shareUrl);
    showToast(copied ? '分享链接已复制' : '当前浏览器不允许复制链接');
  }

  function handleDownloadPoster() {
    if (!article || !sharePoster) return;
    const link = document.createElement('a');
    link.href = sharePoster.imageUrl;
    link.download = `storing-${article.id}-share.png`;
    link.click();
  }

  async function runArticleAction(action: string, task: () => Promise<void>, failureMessage: string) {
    if (pendingAction) return;
    setMoreOpen(false);
    setPendingAction(action);
    try {
      await task();
    } catch (error) {
      const message = error instanceof Error && error.message ? error.message : failureMessage;
      showToast(message);
    } finally {
      setPendingAction(null);
    }
  }

  async function handleRefetchContent() {
    if (!article) return;
    await runArticleAction('refetch', async () => {
      await api.refetchArticle(article.id);
      await mutateArticle();
      onMutate();
      showToast('正文已重新抓取');
    }, '重新抓取正文失败');
  }

  async function handleRegenerateAI() {
    if (!article) return;
    await runArticleAction('ai', async () => {
      await api.regenerateArticleAI(article.id);
      await mutateArticle();
      const settled = await waitForArticleAiCompletion(article.id);
      await mutateArticle();
      onMutate();
      if (settled.aiStatus === 'failed') {
        throw new Error(settled.aiErrorMessage || settled.aiErrorCode || '重新生成摘要失败');
      }
      showToast(settled.aiStatus === 'succeeded' ? '摘要和标签已重新生成' : 'AI 生成仍在后台执行');
    }, '重新生成摘要失败');
  }

  async function handleMoveToCategory(categoryId: number): Promise<CategoryAssignmentOutcome> {
    if (!article || !article.isArchived) return { status: 'failure', message: '文章当前不在归档中，无法修改分类。' };
    if (pendingAction) return { status: 'failure', message: '正在处理其他操作，请稍后再试。' };
    const category = categoryCatalog.categories.find((item) => item.id === categoryId);
    setMoreOpen(false);
    setPendingAction('category');
    try {
      await api.moveArticleToCategory(article.id, categoryId);
      await mutateArticle();
      onMutate();
      await Promise.all([
        refreshCategoryCatalog(),
        detailMutate((key) => typeof key === 'string' && key.startsWith('articles:archive:'), undefined, { revalidate: true }),
      ]);
      setMoveCategoryPickerOpen(false);
      return { status: 'success', message: `已归入${category?.name || '所选分类'}` };
    } catch (error) {
      return assignmentFailure(error, '修改分类失败');
    } finally {
      setPendingAction(null);
    }
  }

  async function handleCreateCategory(name: string) {
    const created = await api.createCategory({
      name,
      description: null,
      includeExamples: [],
      excludeExamples: [],
      color: null,
    });
    void refreshCategoryCatalog().catch((error) => console.error('刷新分类目录失败:', error));
    return created;
  }

  async function handleArchiveToCategory(categoryId?: number): Promise<CategoryAssignmentOutcome> {
    if (!article) return { status: 'failure', message: '文章已关闭，请重新打开归档操作。' };
    if (pendingAction) return { status: 'failure', message: '正在处理其他操作，请稍后再试。' };
    setPendingAction('archive');
    try {
      await api.archive(article.id, categoryId);
      invalidateContentCache(article.id);
      onMutate();
      refreshCounts();
      await Promise.all([
        refreshCategoryCatalog(),
        detailMutate((key) => typeof key === 'string' && key.startsWith('articles:archive:'), undefined, { revalidate: true }),
      ]);
      setArchiveCategoryAssignmentOpen(false);
      onClose();
      return {
        status: 'success',
        message: categoryId ? '已归档到所选分类' : '已归档，正在生成分类建议',
      };
    } catch (error) {
      return assignmentFailure(error, '归档失败');
    } finally {
      setPendingAction(null);
    }
  }

  async function handleReclassifyCategory(fromPicker = false): Promise<CategoryAssignmentOutcome> {
    if (!article) return { status: 'failure', message: '文章已关闭，请重新打开分类操作。' };
    if (pendingAction) return { status: 'failure', message: '正在处理其他操作，请稍后再试。' };
    setMoreOpen(false);
    if (!fromPicker) setMoveCategoryPickerOpen(false);
    setPendingAction('classify');
    try {
      await api.classifyArticle(article.id, true);
      await mutateArticle();
      onMutate();
      await Promise.all([
        refreshCategoryCatalog(),
        detailMutate((key) => typeof key === 'string' && key.startsWith('articles:archive:'), undefined, { revalidate: true }),
      ]);
      if (!fromPicker) showToast('已重新判断分类');
      return { status: 'success', message: '已重新判断分类' };
    } catch (error) {
      return assignmentFailure(error, '重新判断分类失败');
    } finally {
      setPendingAction(null);
    }
  }

  const showArticleSkeleton = isLoading || pendingAction === 'refetch';
  const showAISkeleton = pendingAction === 'ai';
  const aiStatusIndicator = getAiStatusIndicator(article?.aiStatus);
  const aiStatusMessage =
    article?.aiStatus === 'failed'
      ? article?.aiErrorMessage || article?.aiErrorCode || 'AI 生成失败'
      : article?.aiStatus === 'not_configured'
        ? '还没有配置模型，生成已跳过'
        : article?.aiStatus === 'disabled'
          ? '自动生成已关闭'
          : null;
  const aiTokenCount = formatAiTokenCount(article?.aiTotalTokens);
  const aiSummaryMeta = [
    article?.aiModel ? { key: 'model', label: '模型', value: article.aiModel } : null,
    aiTokenCount ? { key: 'tokens', label: 'Token', value: aiTokenCount } : null,
  ].filter(Boolean) as Array<{ key: string; label: string; value: string }>;
  const hasAiSummaryBlock = Boolean(
    showAISkeleton || aiStatusIndicator || article?.aiSummary || article?.aiTags?.length > 0,
  );
  const aiSummaryPending = showAISkeleton
    || (!article?.aiSummary && (article?.aiStatus === 'queued' || article?.aiStatus === 'running'));
  const recordDeleteMode: DeleteConfirmMode | null = currentView === 'archive' && article?.isArchived
    ? 'archive-record'
    : currentView === 'favorites' && article?.isFavorited
      ? 'favorite-record'
      : null;
  const recordDeleteCopy = recordDeleteMode ? deleteConfirmCopy[recordDeleteMode] : null;

  async function handleCopyOriginalUrl() {
    const url = originalUrl || window.location.href;
    const copied = await tryCopyText(url);
    setMoreOpen(false);
    showToast(copied ? '链接已复制' : '当前浏览器不允许复制链接');
  }

  function handleOpenOriginalUrl() {
    if (!originalUrl) return;
    setMoreOpen(false);
    window.open(originalUrl, '_blank', 'noopener,noreferrer');
  }

  async function confirmDeleteArticle() {
    if (!article) return;
    const mode = deleteConfirmMode;
    if (!mode) return;
    const copy = deleteConfirmCopy[mode];
    setDeleteConfirmMode(null);

    await runArticleAction(mode === 'permanent' ? 'permanent-delete' : 'delete', async () => {
      if (mode === 'permanent') {
        await api.permanentlyDeleteArticle(article.id);
      } else if (mode === 'archive-record') {
        await api.deleteArticle(article.id);
      } else {
        await api.toggleFavorite(article.id);
      }
      invalidateContentCache(article.id);
      onMutate({ type: 'remove', articleId: article.id });
      refreshCounts();
      showToast(copy.successLabel);
      onClose();
    }, copy.failureLabel);
  }

  // 收藏功能
  async function handleFavorite() {
    if (!article) return;
    await runArticleAction('favorite', async () => {
      await api.toggleFavorite(article.id);
      invalidateContentCache(article.id);
      mutateArticle();
      onMutate();
      refreshCounts();
      showToast(article.isFavorited ? '已取消收藏' : '已收藏');
    }, article.isFavorited ? '取消收藏失败' : '收藏失败');
  }

  async function handleSubmitDeepAnalysis() {
    if (!article) return;
    const submitted = await deepAnalysisTask.generate();
    setDeepAnalysisConfirmOpen(false);
    if (!submitted) return;
    mutateArticle();
    onMutate();
    showToast('深度解析报告已提交，生成完成后可查看');
  }

  // 归档功能
  async function handleArchive() {
    if (!article) return;
    if (!article.isArchived) {
      setArchiveCategoryAssignmentOpen(true);
      return;
    }
    await runArticleAction('archive', async () => {
        await api.unarchive(article.id);
        invalidateContentCache(article.id);
        showToast('已移回收件箱');
      onMutate();
      refreshCounts();
      onClose();
   }, '移回收件箱失败');
 }

 // 发布功能
 async function handlePublish() {
   if (!article) return;
   const wasPublished = article.isPublished;
   await runArticleAction('publish', async () => {
     if (wasPublished) {
       await api.unpublish(article.id);
       showToast('已取消发布');
     } else {
       await api.publish(article.id);
       showToast('已发布');
     }
     mutateArticle();
     onMutate();
     refreshCounts();
     detailMutate((key) => typeof key === 'string' && key.startsWith('articles:published:'), undefined, { revalidate: true });
   }, wasPublished ? '取消发布失败' : '发布失败');
 }

 return (
    <>
      {/* 顶部导航 */}
      <header
        className="detail-panel-header"
        style={{
          display: 'flex',
          justifyContent: 'space-between',
          alignItems: 'center',
          height: '44px',
          padding: '0 16px',
          background: 'var(--card-bg)',
          borderBottom: '0.5px solid var(--divider)',
          position: 'sticky',
          top: 0,
          // The footer is a sticky layer at z-index 40. Raise the header only while
          // its dropdown is open so the menu can extend over that action bar.
          zIndex: moreOpen ? 60 : 10,
        }}
      >
        <button className="detail-panel-close-btn" onClick={onClose} type="button" style={{ background: 'transparent', border: 'none', padding: '4px', cursor: 'pointer' }}>
          <LeftOutlined style={{ fontSize: '22px', color: 'var(--text)' }} />
        </button>
        <div className="detail-panel-header-actions">
          <div style={{ position: 'relative' }}>
          <button
            className={`detail-panel-action-btn${moreOpen ? ' active' : ''}`}
            type="button"
            aria-expanded={moreOpen}
            onClick={(event) => {
              event.stopPropagation();
              setMoreOpen((open) => !open);
            }}
            style={{ background: 'transparent', border: 'none', padding: '4px', cursor: 'pointer' }}
          >
            <MoreOutlined style={{ fontSize: '22px', color: 'var(--text)', transform: 'rotate(90deg)' }} />
          </button>

          {moreOpen && (
            <>
              <div
                className="detail-more-menu-backdrop"
                onClick={() => setMoreOpen(false)}
              />
              <div className="app-menu detail-more-menu" onClick={(event) => event.stopPropagation()}>
                {isAuthenticated ? (
                  <>
                    <button className="app-menu-item detail-more-menu-item" type="button" onClick={handleRefetchContent} disabled={!!pendingAction}>
                      <ReloadOutlined />
                      <span>{pendingAction === 'refetch' ? '正在抓取…' : '重新抓取正文'}</span>
                    </button>
                    <button className="app-menu-item detail-more-menu-item" type="button" onClick={handleRegenerateAI} disabled={!!pendingAction}>
                      <RobotOutlined />
                      <span>{pendingAction === 'ai' ? '正在生成…' : '重新生成摘要和标签'}</span>
                    </button>
                    <button
                      className="app-menu-item detail-more-menu-item"
                      type="button"
                      onClick={() => {
                        setMoreOpen(false);
                        if (deepAnalysisFailed) {
                          setDeepAnalysisFailureOpen(true);
                        } else {
                          setDeepAnalysisConfirmOpen(true);
                        }
                      }}
                      disabled={deepAnalysisBusy}
                    >
                      <BulbOutlined />
                      <span>
                        {deepAnalysisBusy
                          ? '深度解析报告生成中'
                          : deepAnalysisFailed
                            ? '深度解析报告生成失败'
                            : deepAnalysisSucceeded
                              ? '重新生成深度解析报告'
                              : '生成深度解析报告'}
                      </span>
                    </button>
                    {article?.isArchived && (
                      <button className="app-menu-item detail-more-menu-item" type="button" onClick={() => { setMoreOpen(false); setMoveCategoryPickerOpen(true); }} disabled={!!pendingAction}>
                        <FolderOutlined />
                        <span>{pendingAction === 'category' ? '正在修改…' : '修改分类'}</span>
                      </button>
                    )}
                    {article?.categoryResult?.reviewStatus === 'needs_review' && (
                      <button className="app-menu-item detail-more-menu-item" type="button" onClick={() => { void handleReclassifyCategory(); }} disabled={!!pendingAction}>
                        <RobotOutlined />
                        <span>{pendingAction === 'classify' ? '正在判断…' : '重新判断分类'}</span>
                      </button>
                    )}
                    <div className="detail-more-menu-divider" />
                    <button className="app-menu-item detail-more-menu-item" type="button" onClick={handleCopyOriginalUrl}>
                      <CopyOutlined />
                      <span>复制原文链接</span>
                    </button>
                    {canOpenOriginal && (
                      <button className="app-menu-item detail-more-menu-item" type="button" onClick={handleOpenOriginalUrl}>
                        <ExportOutlined />
                        <span>打开原文</span>
                      </button>
                    )}
                    <div className="detail-more-menu-divider" />
                    {recordDeleteMode && recordDeleteCopy && (
                      <button className="app-menu-item detail-more-menu-item detail-more-menu-item--danger" type="button" onClick={() => { setMoreOpen(false); setDeleteConfirmMode(recordDeleteMode); }} disabled={!!pendingAction}>
                        <DeleteOutlined />
                        <span>{pendingAction === 'delete' ? recordDeleteCopy.pendingLabel : recordDeleteCopy.menuLabel}</span>
                      </button>
                    )}
                    <button className="app-menu-item detail-more-menu-item detail-more-menu-item--danger detail-more-menu-item--permanent" type="button" onClick={() => { setMoreOpen(false); setDeleteConfirmMode('permanent'); }} disabled={!!pendingAction}>
                      <DeleteOutlined />
                      <span>{pendingAction === 'permanent-delete' ? deleteConfirmCopy.permanent.pendingLabel : deleteConfirmCopy.permanent.menuLabel}</span>
                    </button>
                  </>
                ) : (
                  <>
                    <button className="app-menu-item detail-more-menu-item" type="button" onClick={handleCopyOriginalUrl}>
                      <CopyOutlined />
                      <span>复制链接</span>
                    </button>
                    {canOpenOriginal && (
                      <button className="app-menu-item detail-more-menu-item" type="button" onClick={handleOpenOriginalUrl}>
                        <ExportOutlined />
                        <span>打开正文</span>
                      </button>
                    )}
                  </>
                )}

              </div>
            </>
          )}
          </div>
        </div>
      </header>

      {deleteConfirmMode && article && (
        <DeleteConfirmDialog
          mode={deleteConfirmMode}
          articleTitle={article.title}
          loading={pendingAction === 'delete' || pendingAction === 'permanent-delete'}
          onCancel={() => setDeleteConfirmMode(null)}
          onConfirm={confirmDeleteArticle}
        />
      )}

      {deepAnalysisConfirmOpen && article && (
        <section className="confirm-dialog-overlay" role="presentation" onClick={(event) => { if (event.target === event.currentTarget) setDeepAnalysisConfirmOpen(false); }}>
          <div className="confirm-dialog-panel" role="dialog" aria-modal="true" aria-labelledby="deep-analysis-confirm-title" onClick={(event) => event.stopPropagation()}>
            <div className="confirm-dialog-icon" aria-hidden="true"><BulbOutlined /></div>
            <div className="confirm-dialog-content">
              <h2 id="deep-analysis-confirm-title" className="confirm-dialog-title">
                {deepAnalysisSucceeded ? '重新生成深度解析报告？' : '生成深度解析报告？'}
              </h2>
              <p className="confirm-dialog-copy">AI 会解析《{article.title}》的核心论点、关键信息和不同观点。</p>
              <p className="confirm-dialog-note">任务会异步执行；生成完成后可从底部“解析”按钮查看报告。</p>
            </div>
            <div className="confirm-dialog-actions">
              <button className="confirm-dialog-button confirm-dialog-button--secondary" type="button" onClick={() => setDeepAnalysisConfirmOpen(false)}>取消</button>
              <button className="confirm-dialog-button" type="button" onClick={() => { void handleSubmitDeepAnalysis(); }} disabled={deepAnalysisBusy}>
                {deepAnalysisSucceeded ? '重新生成' : '生成报告'}
              </button>
            </div>
          </div>
        </section>
      )}

      {deepAnalysisFailureOpen && article && (
        <section className="confirm-dialog-overlay" role="presentation" onClick={(event) => { if (event.target === event.currentTarget) setDeepAnalysisFailureOpen(false); }}>
          <div className="confirm-dialog-panel confirm-dialog-panel--permanent" role="dialog" aria-modal="true" aria-labelledby="deep-analysis-failure-title" onClick={(event) => event.stopPropagation()}>
            <div className="confirm-dialog-icon confirm-dialog-icon--danger" aria-hidden="true"><ExclamationCircleOutlined /></div>
            <div className="confirm-dialog-content">
              <h2 id="deep-analysis-failure-title" className="confirm-dialog-title">深度报告生成失败</h2>
              <p className="confirm-dialog-copy">可以查看失败原因后重新生成，已有报告不会受影响。</p>
              <p className="confirm-dialog-note">{deepAnalysisErrorMessage}</p>
            </div>
            <div className="confirm-dialog-actions">
              <button className="confirm-dialog-button confirm-dialog-button--secondary" type="button" onClick={() => setDeepAnalysisFailureOpen(false)}>关闭</button>
              <button className="confirm-dialog-button" type="button" onClick={() => { setDeepAnalysisFailureOpen(false); setDeepAnalysisConfirmOpen(true); }}>重新生成</button>
            </div>
          </div>
        </section>
      )}

      {moveCategoryPickerOpen && article && (
        <CategoryPicker
          categories={categoryCatalog.activeCategories}
          recentCategoryIds={categoryRecents.recentCategoryIds}
          currentCategoryId={article.category?.id ?? null}
          loading={categoryCatalog.isLoading || pendingAction === 'category'}
          catalogError={categoryCatalog.error instanceof Error ? categoryCatalog.error.message : null}
          title="修改分类"
          subtitle="分类只用于归档文章；当前分类会保留标记。"
          onClose={() => setMoveCategoryPickerOpen(false)}
          onSelect={handleMoveToCategory}
          onSelectAi={() => handleReclassifyCategory(true)}
          onCreateCategory={handleCreateCategory}
          onRememberCategory={categoryRecents.remember}
          onCatalogRefresh={refreshCategoryCatalog}
          onNotify={showToast}
        />
      )}

      {archiveCategoryAssignmentOpen && article && (
        <CategoryPicker
          categories={categoryCatalog.activeCategories}
          recentCategoryIds={categoryRecents.recentCategoryIds}
          currentCategoryId={null}
          loading={categoryCatalog.isLoading || pendingAction === 'archive'}
          catalogError={categoryCatalog.error instanceof Error ? categoryCatalog.error.message : null}
          title="归档到哪里？"
          subtitle="分类只用于归档文章。选择分类后，文章会移入「归档」；也可以让 AI 判断。"
          onClose={() => setArchiveCategoryAssignmentOpen(false)}
          onSelect={(categoryId) => handleArchiveToCategory(categoryId)}
          onSelectAi={() => handleArchiveToCategory()}
          onCreateCategory={handleCreateCategory}
          onRememberCategory={categoryRecents.remember}
          onCatalogRefresh={refreshCategoryCatalog}
          onNotify={showToast}
        />
      )}

      {sharePoster && article && (
        <SharePosterDialog
          imageUrl={sharePoster.imageUrl}
          onClose={() => setSharePoster(null)}
          onDownload={handleDownloadPoster}
          onCopyLink={handleCopyShareUrl}
          onSystemShare={handleSystemSharePoster}
        />
      )}

      {/* 文章内容 */}
      {showArticleSkeleton ? (
        <div style={{ padding: '16px' }}>
          {/* 标题骨架 */}
          <div style={{ display: 'flex', flexDirection: 'column', gap: '10px', marginBottom: '12px' }}>
            <div className="skeleton-line" style={{ width: '85%', height: 24, borderRadius: '6px' }} />
            <div className="skeleton-line" style={{ width: '55%', height: 24, borderRadius: '6px' }} />
          </div>
          {/* 来源/作者/日期骨架 */}
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '12px' }}>
            <div className="skeleton-line" style={{ width: 48, height: 14 }} />
            <div className="skeleton-line" style={{ width: 1, height: 14 }} />
            <div className="skeleton-line" style={{ width: 40, height: 14 }} />
            <div className="skeleton-line" style={{ width: 1, height: 14 }} />
            <div className="skeleton-line" style={{ width: 64, height: 14 }} />
          </div>
          {/* AI标签骨架 */}
          <div style={{ display: 'flex', gap: '8px', marginBottom: '12px' }}>
            <div className="skeleton-line" style={{ width: 56, height: 24, borderRadius: '4px' }} />
            <div className="skeleton-line" style={{ width: 72, height: 24, borderRadius: '4px' }} />
            <div className="skeleton-line" style={{ width: 48, height: 24, borderRadius: '4px' }} />
          </div>
          {/* AI摘要骨架 */}
          <div style={{ padding: '14px 16px', margin: '8px 0', borderRadius: '8px', background: 'var(--tag-bg)' }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '10px' }}>
              <div className="skeleton-line" style={{ width: 16, height: 16, borderRadius: '50%' }} />
              <div className="skeleton-line" style={{ width: 64, height: 14 }} />
            </div>
            <div style={{ display: 'flex', flexDirection: 'column', gap: '8px' }}>
              <div className="skeleton-line" style={{ width: '100%', height: 14 }} />
              <div className="skeleton-line" style={{ width: '90%', height: 14 }} />
              <div className="skeleton-line" style={{ width: '75%', height: 14 }} />
            </div>
          </div>
          {/* 正文骨架 */}
          <div style={{ display: 'flex', flexDirection: 'column', gap: '14px', marginTop: '16px' }}>
            <div className="skeleton-line" style={{ width: '100%', height: 14 }} />
            <div className="skeleton-line" style={{ width: '95%', height: 14 }} />
            <div className="skeleton-line" style={{ width: '100%', height: 14 }} />
            <div className="skeleton-line" style={{ width: '80%', height: 14 }} />
            <div className="skeleton-line" style={{ width: '100%', height: 14 }} />
            <div className="skeleton-line" style={{ width: '92%', height: 14 }} />
            <div className="skeleton-line" style={{ width: '100%', height: 14 }} />
            <div className="skeleton-line" style={{ width: '60%', height: 14 }} />
            <div className="skeleton-line" style={{ width: '100%', height: 14 }} />
            <div className="skeleton-line" style={{ width: '88%', height: 14 }} />
            <div className="skeleton-line" style={{ width: '100%', height: 14 }} />
            <div className="skeleton-line" style={{ width: '70%', height: 14 }} />
          </div>
        </div>
      ) : article ? (
        <>
          {/* 文章头部 */}
          <div className="detail-panel-content" style={{ padding: '16px' }}>
            {coverImage && (
              <div className="detail-panel-cover">
                <NextImage
                  src={coverImage}
                  alt="文章封面"
                  width={1200}
                  height={511}
                  priority
                  sizes="(max-width: 900px) 100vw, 750px"
                />
              </div>
            )}
            <h1 className="detail-panel-title" style={{ fontSize: '20px', fontWeight: 500, color: 'var(--text)', lineHeight: 1.5, marginBottom: '8px' }}>
              {article.title}
            </h1>
            <div className="detail-panel-meta detail-panel-meta-wechat">
              <div
                className="detail-panel-meta-wechat-avatar"
                aria-hidden="true"
                style={{ '--source-icon-color': sourceIcon.color } as CSSProperties}
              >
                <SourceIcon />
              </div>
              <div className="detail-panel-meta-wechat-body">
                <div className="detail-panel-meta-wechat-primary">
                  <span className="detail-panel-meta-wechat-source">{sourceText}</span>
                  {article.author && article.author !== sourceText && (
                    <>
                      <span className="detail-panel-meta-wechat-divider">·</span>
                      <span className="detail-panel-meta-wechat-author">{article.author}</span>
                    </>
                  )}
                </div>
                <div className="detail-panel-meta-wechat-secondary">
                  <span className="detail-panel-meta-wechat-badge">{detailHeaderBadge}</span>
                  {detailHeaderTime ? <span>{detailHeaderTime}</span> : <DateText dateStr={getArticleDisplayTime(article)} />}
                  {detailHeaderLocation && (
                    <>
                      <span className="detail-panel-meta-wechat-divider">·</span>
                      <span>{detailHeaderLocation}</span>
                    </>
                  )}
                </div>
                {(article.isArchived && article.category || article.categoryResult?.reason) && (
                  <div className="detail-panel-category-status" aria-label="分类状态">
                    {article.isArchived && article.category && (
                      <button className="detail-panel-category-current" type="button" onClick={() => setMoveCategoryPickerOpen(true)}>
                        <span className="detail-panel-category-dot" style={{ background: article.category.color || 'var(--accent)' }} aria-hidden="true" />
                        <span className="detail-panel-category-status-label">当前分类</span>
                        <span className="detail-panel-category-status-value">{article.category.name}</span>
                      </button>
                    )}
                    {article.categoryResult?.reason && (
                      <button
                        className="detail-panel-category-reason-trigger"
                        type="button"
                        aria-label="查看 AI 分类依据"
                        title="查看 AI 分类依据"
                        aria-expanded={categoryReasonOpen}
                        onClick={() => setCategoryReasonOpen(open => !open)}
                      >
                        <InfoCircleOutlined />
                      </button>
                    )}
                    {categoryReasonOpen && article.categoryResult?.reason && (
                      <div className="detail-panel-category-review-popover" role="note">
                        <span className="detail-panel-category-review-label">AI 分类依据</span>
                        <span className="detail-panel-category-review-reason">{article.categoryResult.reason}</span>
                      </div>
                    )}
                  </div>
                )}
              </div>
            </div>
            {hasAiSummaryBlock && (
              <div className="detail-panel-intelligence">
                {/* AI标签 */}
                {aiSummaryPending ? (
                  <div className="detail-panel-tags" style={{ display: 'flex', gap: '8px', flexWrap: 'wrap' }}>
                    <div className="skeleton-line" style={{ width: 56, height: 24, borderRadius: '4px' }} />
                    <div className="skeleton-line" style={{ width: 72, height: 24, borderRadius: '4px' }} />
                    <div className="skeleton-line" style={{ width: 48, height: 24, borderRadius: '4px' }} />
                  </div>
                ) : article.aiTags?.length > 0 && (
                  <div className="detail-panel-tags" style={{ display: 'flex', gap: '8px', flexWrap: 'wrap' }}>
                    {article.aiTags.map((tag: string) => (
                      <span className="article-card-tag" key={tag} style={{ padding: '4px 10px', background: 'var(--tag-bg)', color: 'var(--text-muted)', fontSize: '12px', borderRadius: '4px', whiteSpace: 'nowrap' }}>
                        #{tag}
                      </span>
                    ))}
                  </div>
                )}

                {/* AI摘要 */}
                {aiSummaryPending ? (
                  <div className="ai-summary-block" style={{ background: 'var(--tag-bg)', borderRadius: '8px' }}>
                    <div className="ai-summary-row" aria-hidden="true">
                      <div className="skeleton-line" style={{ width: 16, height: 16, borderRadius: '50%', flexShrink: 0 }} />
                      <div className="skeleton-line" style={{ width: 72, height: 14 }} />
                    </div>
                    <div className="ai-summary-text" style={{ display: 'flex', flexDirection: 'column', gap: '8px' }}>
                      <div className="skeleton-line" style={{ width: '100%', height: 14 }} />
                      <div className="skeleton-line" style={{ width: '90%', height: 14 }} />
                      <div className="skeleton-line" style={{ width: '75%', height: 14 }} />
                    </div>
                  </div>
                ) : (
                  <div className={`ai-summary-block${summaryCollapsed ? ' collapsed' : ''}`} style={{ background: 'var(--tag-bg)', borderRadius: '8px' }}>
                    <button
                      className="ai-summary-row"
                      type="button"
                      onClick={() => setSummaryCollapsed((collapsed) => !collapsed)}
                      aria-expanded={!summaryCollapsed}
                    >
                      <div className="ai-summary-dot" aria-hidden="true" />
                      <span className="ai-summary-title" style={{ fontSize: '14px', fontWeight: 500, color: 'var(--text)', flex: 1 }}>
                        智能摘要
                      </span>
                      {aiStatusIndicator && (
                        <span
                          className={`ai-summary-status is-${aiStatusIndicator.tone}`}
                          title={`AI摘要${aiStatusIndicator.label}`}
                          role="status"
                          aria-label={`AI摘要${aiStatusIndicator.label}`}
                        >
                          {aiStatusIndicator.icon}
                        </span>
                      )}
                      <span className="ai-summary-toggle" aria-hidden="true">
                        {summaryCollapsed ? <DownOutlined /> : <UpOutlined />}
                      </span>
                    </button>
                    {!summaryCollapsed && (
                      <>
                        {article.aiSummary && (
                          <p className="ai-summary-text" style={{ fontSize: '15px', color: 'var(--text-secondary)', lineHeight: 1.6 }}>{article.aiSummary}</p>
                        )}
                        {aiStatusMessage && (
                          <p className="ai-summary-status-message" role="status">{aiStatusMessage}</p>
                        )}
                        {(aiSummaryMeta.length > 0 || article?.aiStatus === 'failed') && (
                          <div className="ai-summary-meta">
                            {aiSummaryMeta.map((item) => (
                              <span key={item.key}>
                                <span className="ai-summary-meta-label">{item.label}</span>
                                {item.value}
                              </span>
                            ))}
                            {article?.aiStatus === 'failed' && (
                              <button type="button" onClick={handleRegenerateAI} disabled={!!pendingAction}>
                                重试
                              </button>
                            )}
                          </div>
                        )}
                      </>
                    )}
                  </div>
                )}
              </div>
            )}
          </div>

          {/* 正文 */}
          <div
            className={`article-content-wrap${isManualCapturedArticle ? ' article-content-wrap--captured' : ''}`}
            style={{ padding: isManualCapturedArticle ? '0 0 16px' : '16px' }}
            onClickCapture={(event) => {
              if (isManualCapturedArticle) return;
              const target = event.target as HTMLElement;
              const img = target.closest('img');
              if (!img || !event.currentTarget.contains(img)) return;

              event.preventDefault();
              event.stopPropagation();
              onOpenImageGallery(img as HTMLImageElement);
            }}
          >
            {isManualCapturedArticle && article?.contentHtml ? (
              <CapturedArticleFrame html={article.contentHtml} title={article.title} />
            ) : readableContentHtml ? (
              <div 
                className="article-body"
                style={{ fontSize: '17px', color: 'var(--text-secondary)', lineHeight: 1.8 }}
            dangerouslySetInnerHTML={{ __html: readableContentHtml }}
          />
            ) : (
              <div style={{ color: 'var(--text-muted)' }}>正在加载正文...</div>
            )}
          </div>
        </>
      ) : (
        <div className="article-content-wrap" style={{ padding: '24px 16px', color: 'var(--text-muted)', lineHeight: 1.7 }}>
          {articleError ? '正文暂时无法加载，可以先通过底部入口阅读原文。' : '正在加载正文...'}
        </div>
      )}

      {/* 底部操作栏 */}
      <footer
        className="detail-panel-footer"
        style={{
          display: 'flex',
          justifyContent: 'space-between',
          alignItems: 'center',
          height: '66px',
          padding: '12px 16px',
          background: 'var(--nav-bg)',
          borderTop: '0.5px solid var(--divider)',
          position: 'fixed',
          bottom: 0,
          right: 0,
          left: 'auto',
          width: 'inherit',
          zIndex: 40,
          boxSizing: 'border-box',
          marginBottom: '-1px',
        }}
      >
        {/* 左侧：阅读原文（仅允许 http/https 协议） */}
        {canOpenOriginal ? (
          <a
            href={originalUrl}
            target="_blank"
            rel="noopener noreferrer"
            title={`${sourceIcon.titlePrefix}：${sourceText}`}
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: '6px',
              color: 'var(--accent)',
              textDecoration: 'none',
              fontSize: '14px',
            }}
          >
            <SourceIcon
              aria-hidden="true"
              style={{
                fontSize: '18px',
                color: sourceIcon.color === 'var(--text-muted)' ? 'var(--accent)' : sourceIcon.color,
              }}
            />
            阅读原文
          </a>
        ) : (
          <span style={{ color: 'var(--text-muted)', fontSize: '14px' }}>{originalLinkStatus}</span>
        )}

        {/* 右侧：操作按钮 —— 游客只显示分享 */}
        <div className="detail-panel-footer-actions">
          {/* 书签按钮 —— 所有用户可用 */}
          {article && <BookmarkButton onClick={handleSaveBookmark} />}
          {isAuthenticated && article && (
            <DeepAnalysisButton
              articleId={article.id}
              hasReport={deepAnalysisSucceeded}
            />
          )}
          {article && isAuthenticated && (
            <>
              <button className="detail-panel-action-btn" onClick={handleArchive} type="button" style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: '4px', background: 'transparent', border: 'none', cursor: 'pointer' }}>
                {article.isArchived ? (
                  <FolderFilled style={{ fontSize: '20px', color: 'var(--accent)' }} />
                ) : (
                  <FolderOutlined style={{ fontSize: '20px', color: 'var(--text)' }} />
                )}
                <span className="detail-panel-action-label" style={{ fontSize: '11px', color: article.isArchived ? 'var(--accent)' : 'var(--text-muted)' }}>{article.isArchived ? '取消归档' : '归档并分类'}</span>
              </button>
              <button className={`detail-panel-action-btn${article.isFavorited ? ' favorited' : ''}`} onClick={handleFavorite} type="button" style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: '4px', background: 'transparent', border: 'none', cursor: 'pointer' }}>
                {article.isFavorited ? (
                  <HeartFilled style={{ fontSize: '20px', color: 'var(--accent)' }} />
                ) : (
                  <HeartOutlined style={{ fontSize: '20px', color: 'var(--text)' }} />
                )}
               <span className="detail-panel-action-label" style={{ fontSize: '11px', color: article.isFavorited ? 'var(--accent)' : 'var(--text-muted)' }}>收藏</span>
             </button>
             <button className={`detail-panel-action-btn${article.isPublished ? ' published' : ''}`} onClick={handlePublish} type="button" disabled={pendingAction === 'publish'} style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: '4px', background: 'transparent', border: 'none', cursor: pendingAction === 'publish' ? 'wait' : 'pointer' }}>
               <GlobalOutlined style={{ fontSize: '20px', color: article.isPublished ? 'var(--accent)' : 'var(--text)' }} />
               <span className="detail-panel-action-label" style={{ fontSize: '11px', color: article.isPublished ? 'var(--accent)' : 'var(--text-muted)' }}>{pendingAction === 'publish' ? '发布中' : article.isPublished ? '取消发布' : '发布'}</span>
             </button>
           </>
         )}
          {article && (
            <button className="detail-panel-action-btn" onClick={handleShare} type="button" style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: '4px', background: 'transparent', border: 'none', cursor: 'pointer' }}>
              <ShareAltOutlined style={{ fontSize: '20px', color: 'var(--text)' }} />
              <span className="detail-panel-action-label" style={{ fontSize: '11px', color: 'var(--text-muted)' }}>{pendingAction === 'share' ? '生成中' : '分享'}</span>
            </button>
          )}
        </div>
      </footer>
    </>
  );
}
