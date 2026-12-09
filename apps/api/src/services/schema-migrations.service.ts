import { sql } from 'drizzle-orm';
import { db, interactivePool } from '../db/index.js';

export type VersionedMigration = {
  key: string;
  run: () => Promise<void>;
};

/**
 * 版本化结构迁移：
 * - 稳态启动只做一次 `SELECT key`（~2ms），业务请求与重启不再执行任何 DDL；
 * - 使用 Postgres advisory lock 串行化多实例并发迁移；
 * - 每个 key 在一个实例上成功后永久记录，失败不会写入，下次启动重试。
 */
export async function runVersionedMigrations(migrations: VersionedMigration[]): Promise<void> {
  const client = await interactivePool.connect();
  let locked = false;
  try {
    await client.query(`
      CREATE TABLE IF NOT EXISTS storing_schema_migrations (
        key TEXT PRIMARY KEY,
        applied_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      )
    `);
    await client.query(`SELECT pg_advisory_lock(hashtext('storing:schema-migrations'))`);
    locked = true;

    const { rows } = await client.query('SELECT key FROM storing_schema_migrations');
    const applied = new Set<string>(rows.map((row: { key: string }) => row.key));

    for (const migration of migrations) {
      if (applied.has(migration.key)) continue;
      try {
        await migration.run();
        await client.query(
          'INSERT INTO storing_schema_migrations (key) VALUES ($1) ON CONFLICT (key) DO NOTHING',
          [migration.key],
        );
        console.log(`[migration] applied ${migration.key}`);
      } catch (error) {
        // 单条迁移失败不应阻断其余启动项；不记录 key，下次启动会重试。
        console.error(`[migration] ${migration.key} 失败:`, error instanceof Error ? error.message : error);
      }
    }
  } finally {
    if (locked) {
      await client.query(`SELECT pg_advisory_unlock(hashtext('storing:schema-migrations'))`).catch(() => undefined);
    }
    client.release();
  }
}

export async function listAppliedMigrations(): Promise<string[]> {
  const result = await db.execute(sql`SELECT key FROM storing_schema_migrations ORDER BY key`);
  return (result as unknown as { rows?: Array<{ key: string }> }).rows?.map((row) => row.key) ?? [];
}
