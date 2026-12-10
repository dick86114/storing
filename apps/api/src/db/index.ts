import '../env.js';
import { drizzle } from 'drizzle-orm/node-postgres';
import pg from 'pg';
import * as schema from './schema.js';

type PoolOptions = {
  max: number;
  statementTimeoutMs: number;
  idleInTransactionTimeoutMs: number;
};

function createPool({ max, statementTimeoutMs, idleInTransactionTimeoutMs }: PoolOptions) {
  const pool = new pg.Pool({
    connectionString: process.env.DATABASE_URL,
    // 显式限定连接数与超时，避免突发流量耗尽连接
    max,
    idleTimeoutMillis: 30000,
    connectionTimeoutMillis: 5000,
    statement_timeout: statementTimeoutMs,
    idle_in_transaction_session_timeout: idleInTransactionTimeoutMs,
    query_timeout: statementTimeoutMs + 5000,
  });
  // 空闲连接被数据库端断开时，pg 会在 Pool 上发出 'error'；没有监听器会直接
  // 触发 Node 未捕获异常并崩掉整个进程。这里只记录，Pool 会自动重建连接。
  pool.on('error', (err) => console.error('[db] unexpected idle client error', err));
  return pool;
}

/**
 * 交互读池：服务于前端/移动端 API 请求，连接少、语句超时短，
 * 保证后台任务绝不把在线请求饿死。
 */
export const interactivePool = createPool({
  max: Math.max(1, Number(process.env.DB_INTERACTIVE_POOL_MAX || 15)),
  statementTimeoutMs: Math.max(1000, Number(process.env.DB_INTERACTIVE_STATEMENT_TIMEOUT_MS || 15000)),
  idleInTransactionTimeoutMs: Math.max(1000, Number(process.env.DB_INTERACTIVE_IDLE_TX_TIMEOUT_MS || 10000)),
});

/**
 * 后台 worker 池：AI 生成、深度分析、批量导入/导出、封面回填等长任务专用，
 * 与交互池物理隔离，防止长事务抢占在线连接。
 */
export const workerPool = createPool({
  max: Math.max(1, Number(process.env.DB_WORKER_POOL_MAX || 5)),
  statementTimeoutMs: Math.max(5000, Number(process.env.DB_WORKER_STATEMENT_TIMEOUT_MS || 60000)),
  idleInTransactionTimeoutMs: Math.max(5000, Number(process.env.DB_WORKER_IDLE_TX_TIMEOUT_MS || 30000)),
});

export const db = drizzle(interactivePool, { schema });
export const workerDb = drizzle(workerPool, { schema });

export async function closeDbPools(): Promise<void> {
  await Promise.allSettled([interactivePool.end(), workerPool.end()]);
}
