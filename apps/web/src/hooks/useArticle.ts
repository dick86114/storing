'use client';

import { useEffect, useMemo, useState } from 'react';
import useSWR from 'swr';
import { api, type ArticleHtmlVariant } from '@/lib/api';
import { useAuth } from '@/components/providers/AuthContext';
import {
  getArticleContentCacheKey,
  readCachedArticleContent,
  writeCachedArticleContent,
} from '@/lib/articleContentCache';

type ArticleCacheState = {
  key: string | null;
  data: any;
  ready: boolean;
};

export function useArticle(
  id: number | null,
  format: 'markdown' | 'html' = 'html',
  htmlVariant: ArticleHtmlVariant = 'desktop'
) {
  const { user } = useAuth();
  const userId = user?.id ?? null;
  const key = useMemo(
    () => (id ? getArticleContentCacheKey(id, format, htmlVariant, userId) : null),
    [id, format, htmlVariant, userId]
  );
  const [cacheState, setCacheState] = useState<ArticleCacheState>({
    key: null,
    data: null,
    ready: false,
  });
  const cachedArticle = cacheState.key === key ? cacheState.data : null;

  useEffect(() => {
    let cancelled = false;

    if (!key) {
      setCacheState({ key: null, data: null, ready: false });
      return;
    }

    setCacheState({ key, data: null, ready: false });
    readCachedArticleContent(key)
      .then((cached) => {
        if (cancelled) return;
        setCacheState({ key, data: cached, ready: true });
      })
      .catch(() => {
        if (cancelled) return;
        setCacheState({ key, data: null, ready: true });
      });

    return () => {
      cancelled = true;
    };
  }, [key]);

  // 不再等待 IndexedDB 就绪才发网络请求：命中缓存时用 fallbackData 立即渲染，
  // 同时请求已经在路上，消除一整个串行 RTT。
  return useSWR(
    key,
    async () => {
      const article = await api.getArticle(id!, format, htmlVariant);
      void writeCachedArticleContent(key!, article);
      return article;
    },
    {
      fallbackData: cachedArticle ?? undefined,
      revalidateOnMount: true,
      revalidateOnFocus: false,
    }
  );
}

export function useArticleMeta(id: number | null, skip = false) {
  return useSWR(id && !skip ? `article-meta:${id}` : null, () => api.getArticleMeta(id!), {
    revalidateOnFocus: false,
  });
}
