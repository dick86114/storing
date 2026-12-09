import type { Metadata } from 'next';
import { PublicPublicationClient } from './PublicPublicationClient';

/**
 * 服务端直达内部 API，消除客户端二次请求瀑布；与 next.config 的 /api 反代目标保持一致。
 * 部署时可用 STORING_API_INTERNAL_BASE 覆盖。
 */
const API_BASE = process.env.STORING_API_INTERNAL_BASE || 'http://localhost:1052/api/v1';

type PublicArticle = {
  title?: string | null;
  aiSummary?: string | null;
  coverImage?: string | null;
  originalUrl?: string | null;
  publicId?: string | null;
};

async function fetchPublication(publicId: string): Promise<{ article: PublicArticle | null; error: boolean }> {
  try {
    const response = await fetch(`${API_BASE}/publications/${encodeURIComponent(publicId)}`, {
      next: { revalidate: 60 },
      headers: { Accept: 'application/json' },
    });
    if (!response.ok) return { article: null, error: true };
    const data = await response.json() as { article?: PublicArticle | null };
    return { article: data.article ?? null, error: !data.article };
  } catch {
    return { article: null, error: true };
  }
}

export async function generateMetadata({ params }: { params: Promise<{ publicId: string }> }): Promise<Metadata> {
  const { publicId } = await params;
  const { article } = await fetchPublication(publicId);
  if (!article) {
    return { title: '文章不存在或已取消发布 · Storing' };
  }
  const title = article.title || 'Storing 公开文章';
  const description = article.aiSummary?.trim() || undefined;
  const images = article.coverImage ? [{ url: article.coverImage }] : undefined;
  return {
    title,
    description,
    openGraph: {
      title,
      description,
      type: 'article',
      images,
      url: `/p/${publicId}`,
    },
    twitter: {
      card: images ? 'summary_large_image' : 'summary',
      title,
      description,
      images: article.coverImage ? [article.coverImage] : undefined,
    },
    alternates: { canonical: `/p/${publicId}` },
  };
}

export default async function PublicPublicationPage({ params }: { params: Promise<{ publicId: string }> }) {
  const { publicId } = await params;
  const { article, error } = await fetchPublication(publicId);
  return <PublicPublicationClient initialArticle={article} initialError={error} publicId={publicId} />;
}
