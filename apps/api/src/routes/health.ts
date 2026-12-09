import { Hono } from 'hono';
import { sql } from 'drizzle-orm';
import { db } from '../db/index.js';

export const healthRoutes = new Hono();

const HEALTH_TIMEOUT_MS = 2000;

async function checkDatabase(): Promise<boolean> {
  let timer: ReturnType<typeof setTimeout> | undefined;
  try {
    const timeout = new Promise<never>((_, reject) => {
      timer = setTimeout(() => reject(new Error('health check timeout')), HEALTH_TIMEOUT_MS);
    });
    await Promise.race([db.execute(sql`SELECT 1`), timeout]);
    return true;
  } catch {
    return false;
  } finally {
    if (timer) clearTimeout(timer);
  }
}

healthRoutes.get('/health', async (c) => {
  const databaseOk = await checkDatabase();
  if (!databaseOk) {
    return c.json({ status: 'unavailable', database: false }, 503);
  }
  return c.json({ status: 'ok', database: true });
});
