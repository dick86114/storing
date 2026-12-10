#!/usr/bin/env node
import { config } from 'dotenv';
import { fileURLToPath } from 'url';
import { dirname, resolve } from 'path';
import { StdioServerTransport } from '@modelcontextprotocol/sdk/server/stdio.js';
import { createStoringMcpServer } from './storing-server.js';

const __dirname = dirname(fileURLToPath(import.meta.url));
config({ path: resolve(__dirname, '../../../.env'), quiet: true });

const apiBase = process.env.STORING_API_BASE || 'http://localhost:1052/api/v1';
const apiKey = process.env.STORING_MCP_API_KEY || '';

if (!apiKey) {
  console.error('Missing STORING_MCP_API_KEY');
  process.exit(1);
}

/**
 * stdio 模式没有 HTTP 请求头可用来按请求解析权限，必须在启动时用静态 Key
 * 调用一次 /mcp/auth/verify 获取真实 scopes。否则 createStoringMcpServer 会
 * 收到空 scopes，collect_url 将永久不被注册。
 */
async function resolveStdioScopes(): Promise<string[]> {
  try {
    const response = await fetch(`${apiBase}/mcp/auth/verify`, {
      headers: { Authorization: `Bearer ${apiKey}` },
      signal: AbortSignal.timeout(10_000),
    });

    if (response.status === 401 || response.status === 403) {
      console.error('STORING_MCP_API_KEY 无效或已吊销，无法启动 MCP stdio 服务。');
      process.exit(1);
    }

    if (!response.ok) {
      console.error(`获取 MCP 权限失败（HTTP ${response.status}），将按完整权限注册并交由 API 复核。`);
      return OPTIMISTIC_SCOPES;
    }

    const payload = await response.json() as { scopes?: unknown };
    if (Array.isArray(payload.scopes)) {
      return payload.scopes.filter((scope): scope is string => typeof scope === 'string' && scope.length > 0);
    }
    return OPTIMISTIC_SCOPES;
  } catch (error) {
    // 网络暂时不可用时不应让本地 MCP 启动失败：按完整权限注册，真正调用时
    // 由 API 依据 Key 复核权限并返回 401/403。
    console.error('无法连接 Storing API 获取权限，将按完整权限注册并交由 API 复核：', error);
    return OPTIMISTIC_SCOPES;
  }
}

const OPTIMISTIC_SCOPES = ['summary:create', 'job:read:self', 'collect:create', 'inbox:write'];

async function main() {
  const scopes = await resolveStdioScopes();
  const server = createStoringMcpServer({
    apiBase,
    staticApiKey: apiKey,
    transport: 'stdio',
    clientAgent: 'Storing MCP stdio client',
    scopes,
  });
  const transport = new StdioServerTransport();
  await server.connect(transport);
  console.error(`Storing MCP stdio server running with API base ${apiBase} (scopes: ${scopes.join(', ') || 'none'})`);

  const shutdown = async (signal: string) => {
    console.error(`Received ${signal}, shutting down Storing MCP stdio server.`);
    try {
      await server.close();
    } catch (error) {
      console.error('Error while closing MCP server:', error);
    } finally {
      process.exit(0);
    }
  };
  process.once('SIGTERM', () => void shutdown('SIGTERM'));
  process.once('SIGINT', () => void shutdown('SIGINT'));
}

main().catch((error) => {
  console.error('Storing MCP stdio server error:', error);
  process.exit(1);
});
