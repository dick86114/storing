#!/usr/bin/env node
import { config } from 'dotenv';
import { createHash } from 'node:crypto';
import { fileURLToPath } from 'url';
import { dirname, resolve } from 'path';
import { serve } from '@hono/node-server';
import { Hono } from 'hono';
import { cors } from 'hono/cors';
import { WebStandardStreamableHTTPServerTransport } from '@modelcontextprotocol/sdk/server/webStandardStreamableHttp.js';
import { createStoringMcpServer } from './storing-server.js';

const __dirname = dirname(fileURLToPath(import.meta.url));
config({ path: resolve(__dirname, '../../../.env'), quiet: true });

const apiBase = process.env.STORING_API_BASE || 'http://localhost:1052/api/v1';
const port = Number(process.env.MCP_HTTP_PORT || 1053);
const allowedOrigins = (process.env.MCP_ALLOWED_ORIGINS || '')
  .split(',')
  .map((origin) => origin.trim())
  .filter(Boolean);

type VerifiedClient = {
  client_id: number;
  client_name: string;
  owner_user_id: number;
  owner_username: string;
  scopes: string[];
};

type VerifyResult =
  | { kind: 'ok'; client: VerifiedClient }
  | { kind: 'unauthorized' }
  | { kind: 'unavailable'; message: string };

function bearerToken(header?: string) {
  if (!header?.startsWith('Bearer ')) return '';
  return header.slice('Bearer '.length).trim();
}

/** 鉴权结果短 TTL LRU：Agent 高频轮询下可砍掉绝大多数重复鉴权 RTT。 */
const AUTH_CACHE_TTL_MS = 45_000;
const AUTH_CACHE_LIMIT = 1_000;

class AuthCache {
  private readonly entries = new Map<string, { client: VerifiedClient; cachedAt: number }>();

  get(token: string) {
    const key = createHash('sha256').update(token).digest('hex');
    const entry = this.entries.get(key);
    if (!entry) return null;
    if (Date.now() - entry.cachedAt > AUTH_CACHE_TTL_MS) {
      this.entries.delete(key);
      return null;
    }
    this.entries.delete(key);
    this.entries.set(key, entry);
    return entry.client;
  }

  set(token: string, client: VerifiedClient) {
    const key = createHash('sha256').update(token).digest('hex');
    this.entries.delete(key);
    this.entries.set(key, { client, cachedAt: Date.now() });
    while (this.entries.size > AUTH_CACHE_LIMIT) {
      const oldest = this.entries.keys().next().value;
      if (oldest === undefined) break;
      this.entries.delete(oldest);
    }
  }

  delete(token: string) {
    this.entries.delete(createHash('sha256').update(token).digest('hex'));
  }
}

const authCache = new AuthCache();

/**
 * 按权限组合复用已预构建的 McpServer 实例：请求借用，完成后归还。
 * 每个实例同一时刻只会服务一个请求，避免 stateless 传输间的状态串扰。
 */
type StoringServer = ReturnType<typeof createStoringMcpServer>;
const SERVER_POOL_LIMIT = 4;
const serverPool = new Map<string, StoringServer[]>();

function scopeKey(scopes: string[]) {
  return [...scopes].sort().join('|');
}

function acquireServer(scopes: string[], clientAgent: string): StoringServer {
  const idle = serverPool.get(scopeKey(scopes))?.pop();
  if (idle) return idle;
  return createStoringMcpServer({ apiBase, transport: 'streamable-http', clientAgent, scopes });
}

function releaseServer(scopes: string[], server: StoringServer) {
  const key = scopeKey(scopes);
  const idle = serverPool.get(key) ?? [];
  if (idle.length < SERVER_POOL_LIMIT) {
    idle.push(server);
    serverPool.set(key, idle);
  }
}

async function verifyApiKey(token: string): Promise<VerifyResult> {
  const cached = authCache.get(token);
  if (cached) return { kind: 'ok', client: cached };

  let response: Response;
  try {
    response = await fetch(`${apiBase}/mcp/auth/verify`, {
      headers: { Authorization: `Bearer ${token}` },
      signal: AbortSignal.timeout(10_000),
    });
  } catch (error) {
    return { kind: 'unavailable', message: error instanceof Error ? error.message : '鉴权服务不可用' };
  }

  if (response.status === 401 || response.status === 403) return { kind: 'unauthorized' };
  if (!response.ok) {
    return { kind: 'unavailable', message: `鉴权服务返回 HTTP ${response.status}` };
  }

  let client: VerifiedClient;
  try {
    client = await response.json() as VerifiedClient;
  } catch {
    return { kind: 'unavailable', message: '鉴权服务返回了无法解析的响应' };
  }
  authCache.set(token, client);
  return { kind: 'ok', client };
}

const app = new Hono();
app.use('/mcp', cors({
  origin: (origin) => {
    if (!origin) return '';
    return allowedOrigins.includes(origin) ? origin : '';
  },
  allowMethods: ['GET', 'POST', 'DELETE', 'OPTIONS'],
  allowHeaders: ['Content-Type', 'Authorization', 'MCP-Protocol-Version', 'Mcp-Session-Id', 'Last-Event-ID', 'X-MCP-Client-Name'],
  exposeHeaders: ['MCP-Protocol-Version', 'Mcp-Session-Id'],
}));

app.get('/health', (c) => c.json({ status: 'ok', transport: 'streamable-http', mode: 'stateless' }));

app.on(['GET', 'POST', 'DELETE'], '/mcp', async (c) => {
  const origin = c.req.header('Origin');
  if (origin && !allowedOrigins.includes(origin)) {
    return c.json({ error: { code: 'MCP_ORIGIN_FORBIDDEN', message: 'Origin 不在允许列表中' } }, 403);
  }

  const token = bearerToken(c.req.header('Authorization'));
  if (!token) {
    c.header('WWW-Authenticate', 'Bearer realm="storing-mcp"');
    return c.json({ error: { code: 'MCP_UNAUTHORIZED', message: '缺少 MCP API Key' } }, 401);
  }

  const verified = await verifyApiKey(token);
  if (verified.kind === 'unavailable') {
    // 后端网络/5xx 故障不能误判为 Key 无效，避免客户端把用户踢下线
    return c.json({ error: { code: 'MCP_AUTH_UNAVAILABLE', message: verified.message } }, 503);
  }
  if (verified.kind === 'unauthorized') {
    c.header('WWW-Authenticate', 'Bearer error="invalid_token"');
    return c.json({ error: { code: 'MCP_UNAUTHORIZED', message: 'MCP API Key 无效' } }, 401);
  }
  const client = verified.client;

  const clientAgent = (c.req.header('X-MCP-Client-Name') || c.req.header('User-Agent') || 'Unknown Streamable HTTP client').slice(0, 240);
  const server = acquireServer(client.scopes, clientAgent);
  const transport = new WebStandardStreamableHTTPServerTransport({
    sessionIdGenerator: undefined,
    enableJsonResponse: true,
  });

  try {
    await server.connect(transport);
    return await transport.handleRequest(c.req.raw, {
      authInfo: {
        token,
        clientId: String(client.client_id),
        scopes: client.scopes,
        extra: {
          ownerUserId: client.owner_user_id,
          ownerUsername: client.owner_username,
          clientName: client.client_name,
        },
      },
    });
  } finally {
    // 无状态请求完成后必须关闭请求级 transport，并把 server 实例归还池中复用
    await transport.close().catch(() => undefined);
    releaseServer(client.scopes, server);
  }
});

const httpServer = serve({ fetch: app.fetch, port }, (info) => {
  console.log(`Storing Streamable HTTP MCP server listening on http://localhost:${info.port}/mcp`);
});

const shutdown = (signal: string) => {
  console.log(`Received ${signal}, shutting down Storing MCP HTTP server.`);
  httpServer.close(() => process.exit(0));
  // 兜底：连接迟迟不释放时强制退出
  setTimeout(() => process.exit(0), 5_000).unref();
};
process.once('SIGTERM', () => shutdown('SIGTERM'));
process.once('SIGINT', () => shutdown('SIGINT'));
