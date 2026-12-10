export type CategorySource = 'ai' | 'user' | 'rule';

export type CategoryReviewStatus = 'confirmed' | 'needs_review' | 'pending';

export interface Category {
  id: number;
  userId: number;
  name: string;
  description: string | null;
  includeExamples: string[];
  excludeExamples: string[];
  color: string | null;
  sortOrder: number;
  isActive: boolean;
  isSystem: boolean;
  createdAt: string | null;
  updatedAt: string | null;
}

export interface ArticleCategoryResult {
  categoryId: number;
  confidence: number | null;
  reason: string | null;
  source: CategorySource;
  reviewStatus: CategoryReviewStatus;
  modelVersion: string | null;
}

export interface Article {
  id: number;
  title: string | null;
  author: string | null;
  source: string | null;
  originalUrl: string | null;
  publishTime: string | null;
  favoritedAt?: string | null;
  archivedAt?: string | null;
  contentMarkdown: string | null;
  contentHtml: string | null;
  coverImage: string | null;
  summary: string | null;
  commentary: string | null;
  tags: string[] | null;
  readStatus: string | null;
  createdAt: string | null;
  // 来自 article_metadata
  isFavorited: boolean;
  isArchived: boolean;
  aiSummary: string | null;
  aiCategory: string | null;
  aiTags: string[];
  aiStatus?: 'not_generated' | 'disabled' | 'not_configured' | 'queued' | 'running' | 'succeeded' | 'failed';
  aiErrorCode?: string | null;
  aiErrorMessage?: string | null;
  aiModel?: string | null;
  aiTotalTokens?: number | null;
  category?: Category | null;
  categoryResult?: ArticleCategoryResult | null;
  deepAnalysis?: ArticleDeepAnalysisSummary | null;
}

// 列表项简化版本（API 列表接口返回）
export interface ArticleListItem {
  id: number;
  title: string;
  author: string | null;
  source: string;
  originalUrl?: string | null;
  publishTime: string | null;
  createdAt: string;
  favoritedAt?: string | null;
  archivedAt?: string | null;
  summary: string;
  aiSummary?: string | null;
  aiTags: string[];
  aiCategory?: string | null;  // AI 分类
  aiStatus?: 'not_generated' | 'disabled' | 'not_configured' | 'queued' | 'running' | 'succeeded' | 'failed';
  aiErrorCode?: string | null;
  aiErrorMessage?: string | null;
  aiModel?: string | null;
  aiTotalTokens?: number | null;
  isFavorited: boolean;
  isArchived?: boolean;
  isPublished?: boolean;
  publicUrl?: string | null;
  publishedAt?: string | null;
  coverImage?: string | null;  // 封面图 URL（可选）
  category?: Category | null;
  categoryResult?: ArticleCategoryResult | null;
  deepAnalysis?: ArticleDeepAnalysisSummary | null;
}

export interface PaginatedResponse<T> {
  articles: T[];
  total: number;
  page: number;
  perPage: number;
  totalPages: number;
}

export interface CategoryCount {
  category: string;
  count: number;
}

export type ViewType = 'inbox' | 'favorites' | 'archive';

export type ArticleBulkAction =
  | 'favorite'
  | 'unfavorite'
  | 'archive'
  | 'unarchive'
  | 'delete'
  | 'permanent_delete'
  | 'publish'
  | 'unpublish';

export interface ArticleBulkIssue {
  articleId: number;
  code: string;
  message?: string;
}

export interface ArticleBulkActionResult {
  requestedCount: number;
  succeededIds: number[];
  skipped: ArticleBulkIssue[];
  failed: ArticleBulkIssue[];
  publications?: Array<{ articleId: number; publicUrl: string }>;
}

export interface ArticleBulkAiResult {
  requestedCount: number;
  queuedIds: number[];
  alreadyQueuedIds: number[];
  failed: ArticleBulkIssue[];
}

export type BulkExportFormat = 'zip' | 'obsidian';

export type BulkExportStatus = 'queued' | 'running' | 'succeeded' | 'failed';

export interface BulkExportJob {
  id: number;
  format: BulkExportFormat;
  status: BulkExportStatus;
  requestedCount: number;
  succeededCount: number;
  failedCount: number;
  downloadUrl: string | null;
  createdAt: string;
  finishedAt: string | null;
  expiresAt: string | null;
}
export interface ArticleDeepAnalysisSummary {
  hasDeepAnalysis: boolean;
  status: 'not_generated' | 'queued' | 'running' | 'succeeded' | 'failed';
  version: number | null;
  generatedAt: string | null;
  stale: boolean;
  errorCode: string | null;
  errorMessage?: string | null;
}


/** 登录用户/管理员的基础资料（Web、扩展、MCP 共用的唯一事实来源）。 */
export interface UserProfile {
  id: number;
  username: string;
  role?: string;
  status?: string;
}

/** 采集/总结任务状态，各端轮询时统一使用。 */
export type McpJobStatus = 'pending' | 'running' | 'completed' | 'failed';

/** MCP/扩展采集任务（camelCase 面向客户端）。 */
export interface CollectJob {
  id: number;
  status: string;
  stage: string;
  title?: string | null;
  articleId?: number | null;
  savedToInbox?: boolean;
  error?: { message: string } | null;
  createdAt?: string;
  updatedAt?: string;
  finishedAt?: string | null;
}

/** 深度分析报告的跨端共享契约（保留 Artifact JSON 的宽松结构）。 */
export interface DeepAnalysisReport {
  version?: number;
  generatedAt?: string | null;
  summary?: string | null;
  sections?: Array<{ title: string; content: string }>;
  reportJson?: Record<string, unknown> | null;
  [key: string]: unknown;
}
