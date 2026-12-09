'use client';

import type { ArticleHtmlVariant } from './api';

const DB_NAME = 'storing-article-content-cache';
const STORE_NAME = 'articles';
const DB_VERSION = 1;
const MAX_CACHE_ENTRIES = 40;
const MAX_CACHE_AGE_MS = 1000 * 60 * 60 * 24 * 30;
const TRIM_THROTTLE_MS = 30_000;

type ArticleContentCacheRecord = {
  key: string;
  data: any;
  cachedAt: number;
};

let dbPromise: Promise<IDBDatabase | null> | null = null;
let lastTrimAt = 0;
let trimTimer: ReturnType<typeof setTimeout> | null = null;

function getCacheDb() {
  if (typeof window === 'undefined' || !('indexedDB' in window)) {
    return Promise.resolve(null);
  }

  if (!dbPromise) {
    dbPromise = new Promise((resolve) => {
      const request = window.indexedDB.open(DB_NAME, DB_VERSION);

      request.onupgradeneeded = () => {
        const db = request.result;
        if (!db.objectStoreNames.contains(STORE_NAME)) {
          const store = db.createObjectStore(STORE_NAME, { keyPath: 'key' });
          store.createIndex('cachedAt', 'cachedAt');
        }
      };

      request.onsuccess = () => resolve(request.result);
      request.onerror = () => resolve(null);
      request.onblocked = () => resolve(null);
    });
  }

  return dbPromise;
}

function withStore<T>(
  mode: IDBTransactionMode,
  action: (store: IDBObjectStore) => IDBRequest<T> | void
) {
  return getCacheDb().then((db) => new Promise<T | undefined>((resolve) => {
    if (!db) {
      resolve(undefined);
      return;
    }

    const transaction = db.transaction(STORE_NAME, mode);
    const store = transaction.objectStore(STORE_NAME);
    const request = action(store);

    if (!request) {
      transaction.oncomplete = () => resolve(undefined);
      transaction.onerror = () => resolve(undefined);
      transaction.onabort = () => resolve(undefined);
      return;
    }

    request.onsuccess = () => resolve(request.result);
    request.onerror = () => resolve(undefined);
  }));
}

/**
 * 缓存 key 按用户隔离，杜绝多账号切换后读到前一个用户的私密正文。
 */
export function getArticleContentCacheKey(
  id: number,
  format: 'markdown' | 'html',
  htmlVariant: ArticleHtmlVariant = 'desktop',
  userId?: number | null
) {
  const owner = userId ? `user:${userId}` : 'guest';
  return `${owner}:article:${id}:${format}:${format === 'html' ? htmlVariant : 'default'}`;
}

export async function readCachedArticleContent(key: string) {
  const record = await withStore<ArticleContentCacheRecord>('readonly', (store) => store.get(key));
  if (!record) return null;

  if (Date.now() - record.cachedAt > MAX_CACHE_AGE_MS) {
    void deleteCachedArticleContent(key);
    return null;
  }

  return record.data;
}

export async function writeCachedArticleContent(key: string, data: any) {
  await withStore('readwrite', (store) => {
    store.put({ key, data, cachedAt: Date.now() } satisfies ArticleContentCacheRecord);
  });
  scheduleTrim();
}

export async function deleteCachedArticleContent(key: string) {
  await withStore('readwrite', (store) => {
    store.delete(key);
  });
}

/** 删除指定用户的全部正文缓存；切换/注销账号时调用以隔离数据。 */
export async function clearArticleContentCacheForUser(userId?: number | null) {
  const prefix = userId ? `user:${userId}:` : 'guest:';
  await deleteByPrefix(prefix);
}

/** 清空全部正文缓存（含旧版未命名空间的 key）。 */
export async function clearArticleContentCache() {
  await withStore('readwrite', (store) => store.clear());
}

/** 删除旧版本遗留的未按用户隔离的缓存 key（article:*）。 */
export async function clearLegacyArticleContentCache() {
  await deleteByPrefix('article:');
}

function scheduleTrim() {
  const now = Date.now();
  if (now - lastTrimAt < TRIM_THROTTLE_MS) return;
  if (trimTimer) return;
  // 延迟执行，避免拖慢打开文章的关键路径
  trimTimer = setTimeout(() => {
    trimTimer = null;
    lastTrimAt = Date.now();
    void trimArticleContentCache();
  }, 1200);
}

/**
 * 通过 cachedAt 索引的 openKeyCursor 流式淘汰，绝不 getAll() 把几十 MB 正文
 * 反序列化进主线程。
 *
 * 索引按 cachedAt 升序遍历；游标落在 'prev' 时从最新到最旧。前 MAX 条且未过期
 * 保留，其余（过期或溢出）直接按主键删除。
 */
async function trimArticleContentCache() {
  const db = await getCacheDb();
  if (!db) return;

  const cutoff = Date.now() - MAX_CACHE_AGE_MS;
  await new Promise<void>((resolve) => {
    const transaction = db.transaction(STORE_NAME, 'readwrite');
    const store = transaction.objectStore(STORE_NAME);
    const index = store.index('cachedAt');
    const request = index.openKeyCursor(null, 'prev');
    let kept = 0;

    request.onsuccess = () => {
      const cursor = request.result;
      if (!cursor) return;
      const cachedAt = Number(cursor.key);
      const withinAge = Number.isFinite(cachedAt) && cachedAt >= cutoff;
      if (withinAge && kept < MAX_CACHE_ENTRIES) {
        kept += 1;
      } else {
        store.delete(cursor.primaryKey);
      }
      cursor.continue();
    };
    request.onerror = () => resolve();
    transaction.oncomplete = () => resolve();
    transaction.onerror = () => resolve();
    transaction.onabort = () => resolve();
  });
}

async function deleteByPrefix(prefix: string) {
  const db = await getCacheDb();
  if (!db) return;

  await new Promise<void>((resolve) => {
    const transaction = db.transaction(STORE_NAME, 'readwrite');
    const store = transaction.objectStore(STORE_NAME);
    const request = store.openCursor();
    request.onsuccess = () => {
      const cursor = request.result;
      if (!cursor) return;
      if (typeof cursor.key === 'string' && cursor.key.startsWith(prefix)) {
        cursor.delete();
      }
      cursor.continue();
    };
    request.onerror = () => resolve();
    transaction.oncomplete = () => resolve();
    transaction.onerror = () => resolve();
    transaction.onabort = () => resolve();
  });
}
