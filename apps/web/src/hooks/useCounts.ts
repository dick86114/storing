'use client';

import { useCallback } from 'react';
import useSWR, { useSWRConfig } from 'swr';
import { api } from '@/lib/api';
import { useAuth } from '@/components/providers/AuthContext';

export function isCountsKey(key: unknown): key is string {
  return typeof key === 'string' && (key.startsWith('counts:') || key === 'counts');
}

export function useCounts() {
  const { mutate } = useSWRConfig();
  const { user, isAuthenticated } = useAuth();
  const countsKey = isAuthenticated && user ? `counts:user:${user.id}` : 'counts:public';

  // 使用合并的 counts API，减少请求次数
  const { data } = useSWR(countsKey, () => api.getCounts(), {
    revalidateOnFocus: false,
  });

  // 稳定引用，避免调用方 effect 每次渲染都重跑并级联请求 /counts
  const refreshCounts = useCallback(() => {
    void mutate(countsKey);
  }, [mutate, countsKey]);

  return {
    inbox: data?.inbox ?? 0,
    favorites: data?.favorites ?? 0,
    archive: data?.archive ?? 0,
    published: data?.published ?? 0,
    refreshCounts,
  };
}
