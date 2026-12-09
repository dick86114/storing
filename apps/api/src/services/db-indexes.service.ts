import { sql } from 'drizzle-orm';
import { db } from '../db/index.js';

/**
 * 需要确保存在的索引定义。
 * 统一使用 CONCURRENTLY 建索引，不锁表、不阻塞生产库读写。
 */
const INDEXES: ReadonlyArray<{ name: string; create: string }> = [
  {
    name: 'idx_article_metadata_user_archived_favorited',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_article_metadata_user_archived_favorited ON article_metadata (user_id, is_archived, is_favorited)',
  },
  {
    name: 'idx_article_metadata_user_published',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_article_metadata_user_published ON article_metadata (user_id, is_published) WHERE is_published = true',
  },
  {
    name: 'idx_categories_user_active_sort',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_categories_user_active_sort ON categories (user_id, is_active, sort_order)',
  },
  {
    name: 'categories_user_active_name_unique',
    create: 'CREATE UNIQUE INDEX CONCURRENTLY IF NOT EXISTS categories_user_active_name_unique ON categories (user_id, name) WHERE is_active = true',
  },
  {
    name: 'categories_user_pending_system_unique',
    create: "CREATE UNIQUE INDEX CONCURRENTLY IF NOT EXISTS categories_user_pending_system_unique ON categories (user_id) WHERE is_system = true AND name = '待整理'",
  },
  {
    name: 'idx_article_metadata_user_category_archived',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_article_metadata_user_category_archived ON article_metadata (user_id, category_id, is_archived)',
  },
  {
    // 单表局部覆盖索引：让首页/归档/收藏/分类/公开流排序全部走索引而非 Seq Scan。
    name: 'idx_article_metadata_inbox_cover',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_article_metadata_inbox_cover ON article_metadata (user_id, created_at DESC, article_id DESC) WHERE is_deleted = false AND is_archived = false AND is_favorited = false',
  },
  {
    name: 'idx_article_metadata_archive_cover',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_article_metadata_archive_cover ON article_metadata (user_id, archived_at DESC, article_id DESC) WHERE is_deleted = false AND is_archived = true',
  },
  {
    name: 'idx_article_metadata_category_archive_cover',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_article_metadata_category_archive_cover ON article_metadata (user_id, category_id, archived_at DESC, article_id DESC) WHERE is_deleted = false AND is_archived = true',
  },
  {
    name: 'idx_article_metadata_favorites_cover',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_article_metadata_favorites_cover ON article_metadata (user_id, favorited_at DESC, article_id DESC) WHERE is_deleted = false AND is_favorited = true',
  },
  {
    name: 'idx_article_metadata_published_cover',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_article_metadata_published_cover ON article_metadata (published_at DESC, article_id DESC) WHERE is_deleted = false AND is_published = true AND public_id IS NOT NULL',
  },
  {
    // 采集 upsert 按 original_url 查重（高频）。
    name: 'idx_articles_original_url',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_articles_original_url ON articles (original_url)',
  },
  {
    name: 'idx_mcp_request_logs_user_created',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_mcp_request_logs_user_created ON mcp_request_logs (user_id, created_at DESC)',
  },
  {
    name: 'idx_collect_jobs_pending',
    create: "CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_collect_jobs_pending ON collect_jobs (request_source, created_at, id) WHERE status = 'pending' AND owner_deleted = false",
  },
  {
    name: 'idx_article_metadata_deleted_updated',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_article_metadata_deleted_updated ON article_metadata (updated_at DESC) WHERE is_deleted = true',
  },
  {
    name: 'idx_article_deep_analyses_user_article_created',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_article_deep_analyses_user_article_created ON article_deep_analyses (user_id, article_id, created_at DESC)',
  },
  {
    name: 'idx_collect_jobs_client_status',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_collect_jobs_client_status ON collect_jobs (client_id, status)',
  },
  {
    name: 'idx_collect_jobs_user_source_created',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_collect_jobs_user_source_created ON collect_jobs (user_id, request_source, created_at DESC, id DESC) WHERE user_id IS NOT NULL',
  },
  {
    name: 'idx_collect_jobs_article',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_collect_jobs_article ON collect_jobs (article_id)',
  },
  {
    name: 'idx_article_metadata_article',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_article_metadata_article ON article_metadata (article_id)',
  },
  {
    name: 'idx_ai_generation_jobs_article',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_ai_generation_jobs_article ON ai_generation_jobs (article_id)',
  },
  // trigram 索引：让 search 路由的 ILIKE '%keyword%' 走 GIN 索引，避免全表扫描
  {
    name: 'idx_articles_title_trgm',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_articles_title_trgm ON articles USING gin (title gin_trgm_ops)',
  },
  {
    name: 'idx_articles_source_trgm',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_articles_source_trgm ON articles USING gin (source gin_trgm_ops)',
  },
  {
    name: 'idx_articles_summary_trgm',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_articles_summary_trgm ON articles USING gin (summary gin_trgm_ops)',
  },
  {
    name: 'idx_article_metadata_ai_summary_trgm',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_article_metadata_ai_summary_trgm ON article_metadata USING gin (ai_summary gin_trgm_ops)',
  },
  {
    name: 'idx_article_metadata_ai_category_trgm',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_article_metadata_ai_category_trgm ON article_metadata USING gin (ai_category gin_trgm_ops)',
  },
  {
    // array_to_string 非 IMMUTABLE 无法建表达式 trigram 索引，改用 GIN 数组索引支持 @> 包含查询
    name: 'idx_article_metadata_ai_tags_gin',
    create: 'CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_article_metadata_ai_tags_gin ON article_metadata USING gin (ai_tags)',
  },
];

/**
 * 运行时确保关键查询索引存在（幂等，可重复执行）。
 *
 * 生产安全要点：
 *  - 使用 CREATE INDEX CONCURRENTLY，不锁表、不阻塞读写
 *  - CONCURRENTLY 不能在事务块里；drizzle db.execute 默认自动提交，满足要求
 *  - CONCURRENTLY 偶发失败会留下 INVALID 索引，每次先清理同名 INVALID 残留再重建
 *  - 单个索引失败不影响其他索引，也不阻塞服务启动
 *
 * 索引依据实际查询模式分析：
 *  - article_metadata(user_id, article_id)：列表/详情 JOIN 的核心条件
 *  - article_metadata(user_id, is_archived, is_favorited)：inbox/favorites/archive 视图过滤与 counts
 *  - article_metadata(user_id, is_published) WHERE is_published：published 部分索引（仅索引已发布行）
 *  - categories(user_id, is_active, sort_order)：归档分类导航和管理列表
 *  - article_metadata(user_id, category_id, is_archived)：分类归档列表和计数
 *  - mcp_request_logs(client_id, created_at DESC)：MCP 限流 COUNT 的时间窗口查询
 *  - collect_jobs(client_id, status)：MCP 并发采集数检查
 *  - collect_jobs(user_id, request_source, created_at DESC)：各端历史任务列表与计数
 */
export async function ensureDatabaseIndexes(): Promise<void> {
  // pg_trgm 扩展支持 ILIKE '%keyword%' 走 GIN trigram 索引（需 superuser，失败则搜索走全表扫描）
  try {
    await db.execute(sql`CREATE EXTENSION IF NOT EXISTS pg_trgm`);
  } catch (error) {
    console.error('[db-indexes] 创建 pg_trgm 扩展失败（搜索将走全表扫描）:', (error as Error).message);
  }

  for (const { name, create } of INDEXES) {
    try {
      // 清理 CONCURRENTLY 失败残留的 INVALID 索引（若有），否则 IF NOT EXISTS 会跳过重建
      const invalid = await db.execute(sql`
        SELECT i.indexrelid::regclass::text AS index_name
        FROM pg_index i
        JOIN pg_class c ON c.oid = i.indexrelid
        WHERE c.relname = ${name} AND NOT i.indisvalid
      `);
      if (invalid.rows.length > 0) {
        await db.execute(sql.raw(`DROP INDEX ${name}`));
      }

      await db.execute(sql.raw(create));
    } catch (error) {
      console.error(`[db-indexes] 创建索引 ${name} 失败:`, (error as Error).message);
    }
  }

  // 清理 100% 冗余索引（与唯一索引/主键重复），消除 2× 写入与 vacuum 开销。
  const redundantIndexes = [
    'idx_article_metadata_user_article', // 与 article_metadata_user_article_unique 重复
    'idx_mcp_request_logs_client_created', // 与 mcp_request_logs_client_created_idx 重复
    'user_ai_settings_user_id_idx', // 与 user_ai_settings 主键重复
  ];
  for (const name of redundantIndexes) {
    try {
      await db.execute(sql.raw(`DROP INDEX CONCURRENTLY IF EXISTS ${name}`));
    } catch (error) {
      console.error(`[db-indexes] 清理冗余索引 ${name} 失败:`, (error as Error).message);
    }
  }
}
