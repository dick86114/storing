import { Hono } from 'hono';
import { deleteCookie, getCookie, setCookie } from 'hono/cookie';
import { db } from '../db/index.js';
import { adminAuditLogs, articleMetadata, articles, collectJobs, mcpClients, mcpRequestLogs, mobileSessions, users, wechatImportJobs } from '../db/schema.js';
import { and, count, desc, eq, gt, ilike, inArray, isNull, or, sql } from 'drizzle-orm';
import bcrypt from 'bcrypt';
import { z } from 'zod';
import { requireAuth, requireAdmin, requireAndroidAuth, requireExtensionAuth, requireMacOSAuth, getCurrentUser, generateClientAccessToken, generateMacOSAccessToken, generateMobileAccessToken } from '../middleware/auth.js';
import { getConfiguredAdminStatus, resetConfiguredAdminPassword } from '../services/admin-bootstrap.service.js';
import { writeAdminAudit } from '../services/admin-audit.service.js';
import { clearAdminTrash, clearAdminTrashOrphans } from '../services/admin-trash.service.js';
import { generateSummaryAndTags } from '../services/ai.service.js';
import { checkLoginRateLimit, clearLoginFailures, getLoginRateLimitKey, recordLoginFailure } from '../services/login-rate-limit.service.js';
import { createMobileSession, listMobileSessions, migrateLegacyMacSession, revokeMobileSession, revokeMobileSessionByRefreshToken, revokeMobileSessionsForUser, rotateMobileSession, validateMobileDevice } from '../services/mobile-session.service.js';
import { createWebSession, formatWebSessionCookie, revokeWebSessionByCookie, upgradeLegacyWebJwt, verifyWebSessionCookie } from '../services/web-session.service.js';

export const authRoutes = new Hono();

const PASSWORD_HASH_COST = 12;
const WEB_SESSION_COOKIE_MAX_AGE = 365 * 24 * 60 * 60;

function isSecureWebRequest(c: any) {
  const forwardedProto = c.req.header('x-forwarded-proto')?.split(',')[0]?.trim().toLowerCase();
  if (forwardedProto) return forwardedProto === 'https';
  return new URL(c.req.url).protocol === 'https:';
}

function writeWebSessionCookie(c: any, sessionId: string, cookieSecret: string) {
  setCookie(c, 'storing_session', formatWebSessionCookie(sessionId, cookieSecret), {
    httpOnly: true,
    secure: isSecureWebRequest(c),
    sameSite: 'Lax',
    path: '/',
    maxAge: WEB_SESSION_COOKIE_MAX_AGE,
  });
}

function clearLegacyWebCookie(c: any) {
  deleteCookie(c, 'storing_token', {
    secure: isSecureWebRequest(c),
    sameSite: 'Lax',
    path: '/',
  });
}

const adminCreateUserSchema = z.object({
  username: z.string().trim().min(2, '用户名至少 2 个字符').max(64, '用户名过长'),
  password: z.string().min(12, '密码至少需要 12 个字符').max(256, '密码过长'),
  role: z.enum(['admin', 'user', 'service']).default('user'),
  status: z.enum(['active', 'disabled']).default('active'),
});

const adminUpdateUserSchema = z.object({
  username: z.string().trim().min(2, '用户名至少 2 个字符').max(64, '用户名过长').optional(),
  role: z.enum(['admin', 'user', 'service']).optional(),
  status: z.enum(['active', 'disabled']).optional(),
  password: z.string().min(12, '密码至少需要 12 个字符').max(256, '密码过长').optional(),
});

const adminDeleteUserSchema = z.object({
  confirm_username: z.string().trim().min(2, '请输入目标用户名以确认删除').max(64, '用户名过长'),
});

const resetConfiguredAdminPasswordSchema = z.object({
  confirm_username: z.string().trim().min(2, '请输入管理员用户名以确认操作'),
});


const mobileDeviceSchema = z.object({
  deviceId: z.string().trim(),
  deviceName: z.string().trim(),
  appVersion: z.string().trim(),
});

const mobileLoginSchema = z.object({
  username: z.string().trim().min(1, '请输入用户名').max(64, '用户名过长'),
  password: z.string().min(1, '请输入密码').max(256, '密码过长'),
  device: mobileDeviceSchema,
});

const mobileRefreshSchema = z.object({
  refresh_token: z.string().min(40, '刷新令牌无效').max(128, '刷新令牌无效'),
  device: mobileDeviceSchema.optional(),
});

const mobileLogoutSchema = z.object({
  refresh_token: z.string().min(40, '刷新令牌无效').max(128, '刷新令牌无效'),
});

function timestampToIso(value: unknown) {
  if (!value) return null;
  if (value instanceof Date) return value.toISOString();
  const raw = String(value);
  const normalized = /^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}/.test(raw) ? `${raw.replace(' ', 'T')}Z` : raw;
  const date = new Date(normalized);
  return Number.isNaN(date.getTime()) ? raw : date.toISOString();
}

function serializeAdminTrashBulkResult(result: Awaited<ReturnType<typeof clearAdminTrash>>) {
  return {
    scope: result.scope,
    attempted: result.attempted,
    succeeded: result.succeeded,
    failed: result.failed,
    deleted_metadata: result.deletedMetadata,
    deleted_articles: result.deletedArticles,
    failures: result.failures.map((failure) => ({
      article_id: failure.articleId,
      user_id: failure.userId ?? null,
      title: failure.title,
      reason: failure.reason,
    })),
  };
}

function serializeUser(user: any) {
  return {
    id: user.id,
    username: user.username,
    role: user.role,
    status: user.status,
    created_at: timestampToIso(user.createdAt),
    updated_at: timestampToIso(user.updatedAt),
    last_login_at: timestampToIso(user.lastLoginAt),
    mcp_client_count: Number(user.mcpClientCount ?? 0),
    active_mcp_client_count: Number(user.activeMcpClientCount ?? 0),
    mcp_request_count: Number(user.mcpRequestCount ?? 0),
    last_mcp_used_at: timestampToIso(user.lastMcpUsedAt),
    inbox_count: Number(user.inboxCount ?? 0),
    archive_count: Number(user.archiveCount ?? 0),
    favorite_count: Number(user.favoriteCount ?? 0),
  };
}


function serializeMobileUser(user: { id: number; username: string; role: string; status: string }) {
  return { id: user.id, username: user.username, role: user.role, status: user.status };
}

function serializeMobileSession(session: Awaited<ReturnType<typeof listMobileSessions>>[number]) {
  return {
    id: session.id,
    device_id: session.deviceId,
    device_name: session.deviceName,
    app_version: session.appVersion,
    created_at: timestampToIso(session.createdAt),
    last_used_at: timestampToIso(session.lastUsedAt),
    expires_at: timestampToIso(session.expiresAt),
    revoked_at: timestampToIso(session.revokedAt),
  };
}

function mobileAuthResponse(user: { id: number; username: string; role: string; status: string }, session: { id: string; expiresAt: Date }, refreshToken: string) {
  return {
    access_token: generateMobileAccessToken(user.id, session.id),
    access_token_expires_in: 30 * 60,
    refresh_token: refreshToken,
    refresh_token_expires_in: 90 * 24 * 60 * 60,
    user: serializeMobileUser(user),
    session: {
      id: session.id,
      expires_at: timestampToIso(session.expiresAt),
    },
  };
}

function extensionAuthResponse(user: { id: number; username: string; role: string; status: string }, session: { id: string; expiresAt: Date }, refreshToken: string) {
  return {
    access_token: generateClientAccessToken(user.id, session.id, 'browser_extension'),
    access_token_expires_in: 30 * 60,
    refresh_token: refreshToken,
    refresh_token_expires_in: 90 * 24 * 60 * 60,
    user: serializeMobileUser(user),
    session: {
      id: session.id,
      expires_at: timestampToIso(session.expiresAt),
    },
  };
}

function macosAuthResponse(user: { id: number; username: string; role: string; status: string }, session: { id: string; expiresAt: Date }, refreshToken: string) {
  return {
    access_token: generateMacOSAccessToken(user.id, session.id),
    access_token_expires_in: 30 * 60,
    refresh_token: refreshToken,
    refresh_token_expires_in: 90 * 24 * 60 * 60,
    user: serializeMobileUser(user),
    session: {
      id: session.id,
      expires_at: timestampToIso(session.expiresAt),
    },
  };
}

async function handleInactiveRefreshUser(c: any, userId: number, clientType: 'android' | 'browser_extension' | 'macos') {
  const [user] = await db
    .select({ id: users.id, status: users.status })
    .from(users)
    .where(eq(users.id, userId))
    .limit(1);
  await revokeMobileSessionsForUser(userId, clientType);
  if (!user) {
    return c.json({ error: { code: 'INVALID_REFRESH_TOKEN', message: '登录已失效，请重新登录' } }, 401);
  }
  if (user.status !== 'active') {
    return c.json({ error: { code: 'USER_DISABLED', message: '用户已禁用' } }, 403);
  }
  return c.json({ error: { code: 'INVALID_REFRESH_TOKEN', message: '登录已失效，请重新登录' } }, 401);
}

async function getAdminTargetUser(targetUserId: number) {
  const [targetUser] = await db
    .select({ id: users.id, username: users.username, role: users.role, status: users.status })
    .from(users)
    .where(eq(users.id, targetUserId))
    .limit(1);
  return targetUser ?? null;
}

function getAdminLibraryViewCondition(view: string) {
  if (view === 'favorites') return eq(articleMetadata.isFavorited, true);
  if (view === 'archive') return eq(articleMetadata.isArchived, true);
  return and(
    sql`COALESCE(${articleMetadata.isArchived}, FALSE) = FALSE`,
    sql`COALESCE(${articleMetadata.isFavorited}, FALSE) = FALSE`,
  );
}

function serializeAdminLibraryArticle(article: any) {
  return {
    id: article.id,
    title: article.title,
    author: article.author,
    source: article.source,
    original_url: article.originalUrl,
    publish_time: timestampToIso(article.publishTime),
    cover_image: article.coverImage,
    source_type: article.sourceType,
    client_id: article.clientId,
    client_name: article.clientName,
    is_favorited: Boolean(article.isFavorited),
    is_archived: Boolean(article.isArchived),
    ai_summary: article.aiSummary,
    created_at: timestampToIso(article.createdAt),
    updated_at: timestampToIso(article.updatedAt),
  };
}

/** POST /extension/auth/login. Browser extensions use revocable Bearer sessions, never browser cookies. */
authRoutes.post('/extension/auth/login', async (c) => {
  const parsed = mobileLoginSchema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) return c.json({ error: { code: 'BAD_REQUEST', message: parsed.error.errors[0]?.message || '参数错误' } }, 400);

  let device;
  try {
    device = validateMobileDevice(parsed.data.device);
  } catch (error) {
    return c.json({ error: { code: 'BAD_REQUEST', message: error instanceof Error ? error.message : '设备信息无效' } }, 400);
  }

  const rateLimitKey = getLoginRateLimitKey({
    username: parsed.data.username,
    forwardedFor: c.req.header('X-Forwarded-For'),
    trustProxy: process.env.TRUST_PROXY === 'true',
  });
  const rateLimit = checkLoginRateLimit(rateLimitKey);
  if (!rateLimit.allowed) {
    c.header('Retry-After', String(rateLimit.retryAfterSeconds));
    return c.json({ error: { code: 'LOGIN_RATE_LIMITED', message: '登录尝试过于频繁，请稍后再试' } }, 429);
  }

  const [user] = await db.select().from(users).where(eq(users.username, parsed.data.username)).limit(1);
  if (!user || user.status !== 'active' || !(await bcrypt.compare(parsed.data.password, user.passwordHash))) {
    recordLoginFailure(rateLimitKey);
    return c.json({ error: { code: 'INVALID_CREDENTIALS', message: '用户名或密码错误' } }, 401);
  }

  clearLoginFailures(rateLimitKey);
  await db.update(users).set({ lastLoginAt: new Date() }).where(eq(users.id, user.id));
  const created = await createMobileSession({ userId: user.id, device, clientType: 'browser_extension' });
  return c.json(extensionAuthResponse(user, created.session, created.refreshToken));
});

/** POST /extension/auth/refresh */
authRoutes.post('/extension/auth/refresh', async (c) => {
  const parsed = mobileRefreshSchema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) return c.json({ error: { code: 'BAD_REQUEST', message: parsed.error.errors[0]?.message || '参数错误' } }, 400);

  let device;
  try {
    device = parsed.data.device ? validateMobileDevice(parsed.data.device) : undefined;
  } catch (error) {
    return c.json({ error: { code: 'BAD_REQUEST', message: error instanceof Error ? error.message : '设备信息无效' } }, 400);
  }

  const rotated = await rotateMobileSession(parsed.data.refresh_token, device, 'browser_extension');
  if (!rotated) return c.json({ error: { code: 'INVALID_REFRESH_TOKEN', message: '登录已失效，请重新登录' } }, 401);

  const [user] = await db.select({ id: users.id, username: users.username, role: users.role, status: users.status }).from(users).where(eq(users.id, rotated.userId)).limit(1);
  if (!user || user.status !== 'active') {
    if (user) await revokeMobileSessionsForUser(user.id, 'browser_extension');
    return handleInactiveRefreshUser(c, rotated.userId, 'browser_extension');
  }

  return c.json(extensionAuthResponse(user, rotated.session, rotated.refreshToken));
});

/** POST /extension/auth/logout */
authRoutes.post('/extension/auth/logout', async (c) => {
  const parsed = mobileLogoutSchema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) return c.json({ error: { code: 'BAD_REQUEST', message: parsed.error.errors[0]?.message || '参数错误' } }, 400);
  await revokeMobileSessionByRefreshToken(parsed.data.refresh_token, 'browser_extension');
  return c.json({ revoked: true });
});

/** GET /extension/auth/session */
authRoutes.get('/extension/auth/session', requireExtensionAuth, async (c) => {
  const user = getCurrentUser(c);
  return c.json({ user: serializeMobileUser(user) });
});

/**
 * Native Android login. Browser login deliberately remains cookie-only.
 * POST /mobile/auth/login
 */
authRoutes.post('/mobile/auth/login', async (c) => {
  const parsed = mobileLoginSchema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) return c.json({ error: { code: 'BAD_REQUEST', message: parsed.error.errors[0]?.message || '参数错误' } }, 400);

  let device;
  try {
    device = validateMobileDevice(parsed.data.device);
  } catch (error) {
    return c.json({ error: { code: 'BAD_REQUEST', message: error instanceof Error ? error.message : '设备信息无效' } }, 400);
  }

  const rateLimitKey = getLoginRateLimitKey({
    username: parsed.data.username,
    forwardedFor: c.req.header('X-Forwarded-For'),
    trustProxy: process.env.TRUST_PROXY === 'true',
  });
  const rateLimit = checkLoginRateLimit(rateLimitKey);
  if (!rateLimit.allowed) {
    c.header('Retry-After', String(rateLimit.retryAfterSeconds));
    return c.json({ error: { code: 'LOGIN_RATE_LIMITED', message: '登录尝试过于频繁，请稍后再试' } }, 429);
  }

  const [user] = await db.select().from(users).where(eq(users.username, parsed.data.username)).limit(1);
  if (!user || user.status !== 'active' || !(await bcrypt.compare(parsed.data.password, user.passwordHash))) {
    recordLoginFailure(rateLimitKey);
    return c.json({ error: { code: 'INVALID_CREDENTIALS', message: '用户名或密码错误' } }, 401);
  }

  clearLoginFailures(rateLimitKey);
  await db.update(users).set({ lastLoginAt: new Date() }).where(eq(users.id, user.id));
  const created = await createMobileSession({ userId: user.id, device });
  return c.json(mobileAuthResponse(user, created.session, created.refreshToken));
});

/** POST /mobile/auth/refresh */
authRoutes.post('/mobile/auth/refresh', async (c) => {
  const parsed = mobileRefreshSchema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) return c.json({ error: { code: 'BAD_REQUEST', message: parsed.error.errors[0]?.message || '参数错误' } }, 400);

  let device;
  try {
    device = parsed.data.device ? validateMobileDevice(parsed.data.device) : undefined;
  } catch (error) {
    return c.json({ error: { code: 'BAD_REQUEST', message: error instanceof Error ? error.message : '设备信息无效' } }, 400);
  }

  const rotated = await rotateMobileSession(parsed.data.refresh_token, device);
  if (!rotated) return c.json({ error: { code: 'INVALID_REFRESH_TOKEN', message: '登录已失效，请重新登录' } }, 401);

  const [user] = await db.select({ id: users.id, username: users.username, role: users.role, status: users.status }).from(users).where(eq(users.id, rotated.userId)).limit(1);
  if (!user || user.status !== 'active') {
    return handleInactiveRefreshUser(c, rotated.userId, 'android');
  }

  return c.json(mobileAuthResponse(user, rotated.session, rotated.refreshToken));
});

/** POST /mobile/auth/logout */
authRoutes.post('/mobile/auth/logout', async (c) => {
  const parsed = mobileLogoutSchema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) return c.json({ error: { code: 'BAD_REQUEST', message: parsed.error.errors[0]?.message || '参数错误' } }, 400);
  await revokeMobileSessionByRefreshToken(parsed.data.refresh_token);
  return c.json({ revoked: true });
});

/** GET /mobile/auth/sessions */
authRoutes.get('/mobile/auth/sessions', requireAndroidAuth, async (c) => {
  const user = getCurrentUser(c);
  return c.json({ sessions: (await listMobileSessions(user.id, 'android')).map(serializeMobileSession) });
});

/** DELETE /mobile/auth/sessions/:id */
authRoutes.delete('/mobile/auth/sessions/:id', requireAndroidAuth, async (c) => {
  const user = getCurrentUser(c);
  const id = c.req.param('id');
  if (!id || !/^[0-9a-f-]{36}$/i.test(id)) return c.json({ error: { code: 'BAD_REQUEST', message: '会话 ID 无效' } }, 400);
  const revoked = await revokeMobileSession(id, user.id, 'android');
  if (!revoked) return c.json({ error: { code: 'NOT_FOUND', message: '会话不存在或已失效' } }, 404);
  return c.json({ revoked: true });
});

/** POST /macos/auth/login. macOS 客户端复用登录限流与设备校验。 */
authRoutes.post('/macos/auth/login', async (c) => {
  const parsed = mobileLoginSchema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) return c.json({ error: { code: 'BAD_REQUEST', message: parsed.error.errors[0]?.message || '参数错误' } }, 400);

  let device;
  try {
    device = validateMobileDevice(parsed.data.device);
  } catch (error) {
    return c.json({ error: { code: 'BAD_REQUEST', message: error instanceof Error ? error.message : '设备信息无效' } }, 400);
  }

  const rateLimitKey = getLoginRateLimitKey({
    username: parsed.data.username,
    forwardedFor: c.req.header('X-Forwarded-For'),
    trustProxy: process.env.TRUST_PROXY === 'true',
  });
  const rateLimit = checkLoginRateLimit(rateLimitKey);
  if (!rateLimit.allowed) {
    c.header('Retry-After', String(rateLimit.retryAfterSeconds));
    return c.json({ error: { code: 'LOGIN_RATE_LIMITED', message: '登录尝试过于频繁，请稍后再试' } }, 429);
  }

  const [user] = await db.select().from(users).where(eq(users.username, parsed.data.username)).limit(1);
  if (!user || user.status !== 'active' || !(await bcrypt.compare(parsed.data.password, user.passwordHash))) {
    recordLoginFailure(rateLimitKey);
    return c.json({ error: { code: 'INVALID_CREDENTIALS', message: '用户名或密码错误' } }, 401);
  }

  clearLoginFailures(rateLimitKey);
  await db.update(users).set({ lastLoginAt: new Date() }).where(eq(users.id, user.id));
  const created = await createMobileSession({ userId: user.id, device, clientType: 'macos' });
  return c.json(macosAuthResponse(user, created.session, created.refreshToken));
});

/** POST /macos/auth/refresh */
authRoutes.post('/macos/auth/refresh', async (c) => {
  const parsed = mobileRefreshSchema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) return c.json({ error: { code: 'BAD_REQUEST', message: parsed.error.errors[0]?.message || '参数错误' } }, 400);

  let device;
  try {
    device = parsed.data.device ? validateMobileDevice(parsed.data.device) : undefined;
  } catch (error) {
    return c.json({ error: { code: 'BAD_REQUEST', message: error instanceof Error ? error.message : '设备信息无效' } }, 400);
  }

  const rotated = await rotateMobileSession(parsed.data.refresh_token, device, 'macos');
  if (!rotated) return c.json({ error: { code: 'INVALID_REFRESH_TOKEN', message: '登录已失效，请重新登录' } }, 401);

  const [user] = await db.select({ id: users.id, username: users.username, role: users.role, status: users.status }).from(users).where(eq(users.id, rotated.userId)).limit(1);
  if (!user || user.status !== 'active') {
    if (user) await revokeMobileSessionsForUser(user.id, 'macos');
    return handleInactiveRefreshUser(c, rotated.userId, 'macos');
  }

  return c.json(macosAuthResponse(user, rotated.session, rotated.refreshToken));
});

/** POST /macos/auth/migrate-legacy */
authRoutes.post('/macos/auth/migrate-legacy', async (c) => {
  const parsed = mobileRefreshSchema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) return c.json({ error: { code: 'BAD_REQUEST', message: parsed.error.errors[0]?.message || '参数错误' } }, 400);

  let device;
  try {
    device = parsed.data.device ? validateMobileDevice(parsed.data.device) : undefined;
  } catch (error) {
    return c.json({ error: { code: 'BAD_REQUEST', message: error instanceof Error ? error.message : '设备信息无效' } }, 400);
  }

  const migrated = await migrateLegacyMacSession(parsed.data.refresh_token, device);
  if (!migrated) return c.json({ error: { code: 'INVALID_REFRESH_TOKEN', message: '登录已失效，请重新登录' } }, 401);

  const [user] = await db.select({ id: users.id, username: users.username, role: users.role, status: users.status }).from(users).where(eq(users.id, migrated.userId)).limit(1);
  if (!user || user.status !== 'active') {
    await revokeMobileSessionsForUser(migrated.userId, 'macos');
    return handleInactiveRefreshUser(c, migrated.userId, 'macos');
  }

  return c.json(macosAuthResponse(user, migrated.session, migrated.refreshToken));
});

/** POST /macos/auth/logout */
authRoutes.post('/macos/auth/logout', async (c) => {
  const parsed = mobileLogoutSchema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) return c.json({ error: { code: 'BAD_REQUEST', message: parsed.error.errors[0]?.message || '参数错误' } }, 400);
  await revokeMobileSessionByRefreshToken(parsed.data.refresh_token, 'macos');
  return c.json({ revoked: true });
});

/** GET /macos/auth/session */
authRoutes.get('/macos/auth/session', requireMacOSAuth, async (c) => {
  const user = getCurrentUser(c);
  return c.json({ user: serializeMobileUser(user) });
});

/** GET /macos/auth/sessions */
authRoutes.get('/macos/auth/sessions', requireMacOSAuth, async (c) => {
  const user = getCurrentUser(c);
  return c.json({ sessions: (await listMobileSessions(user.id, 'macos')).map(serializeMobileSession) });
});

/** DELETE /macos/auth/sessions/:id */
authRoutes.delete('/macos/auth/sessions/:id', requireMacOSAuth, async (c) => {
  const user = getCurrentUser(c);
  const id = c.req.param('id');
  if (!id || !/^[0-9a-f-]{36}$/i.test(id)) return c.json({ error: { code: 'BAD_REQUEST', message: '会话 ID 无效' } }, 400);
  const revoked = await revokeMobileSession(id, user.id, 'macos');
  if (!revoked) return c.json({ error: { code: 'NOT_FOUND', message: '会话不存在或已失效' } }, 404);
  return c.json({ revoked: true });
});

/**
 * 登录
 * POST /auth/login
 */
authRoutes.post('/login', async (c) => {
  try {
    const body = await c.req.json().catch(() => null);
    const username = typeof body?.username === 'string' ? body.username.trim() : '';
    const password = typeof body?.password === 'string' ? body.password : '';

    if (!username || !password || username.length > 64 || password.length > 256) {
      return c.json({ error: { code: 'MISSING_FIELDS', message: '请输入有效的用户名和密码' } }, 400);
    }

    const rateLimitKey = getLoginRateLimitKey({
      username,
      forwardedFor: c.req.header('X-Forwarded-For'),
      trustProxy: process.env.TRUST_PROXY === 'true',
    });
    const rateLimit = checkLoginRateLimit(rateLimitKey);
    if (!rateLimit.allowed) {
      c.header('Retry-After', String(rateLimit.retryAfterSeconds));
      return c.json({ error: { code: 'LOGIN_RATE_LIMITED', message: '登录尝试过于频繁，请稍后再试' } }, 429);
    }

    // 查找用户
    const [user] = await db
      .select()
      .from(users)
      .where(eq(users.username, username));

    if (!user || user.status !== 'active') {
      recordLoginFailure(rateLimitKey);
      return c.json({ error: { code: 'INVALID_CREDENTIALS', message: '用户名或密码错误' } }, 401);
    }

    // 验证密码
    const valid = await bcrypt.compare(password, user.passwordHash);
    if (!valid) {
      recordLoginFailure(rateLimitKey);
      return c.json({ error: { code: 'INVALID_CREDENTIALS', message: '用户名或密码错误' } }, 401);
    }
    clearLoginFailures(rateLimitKey);

    await db.update(users).set({ lastLoginAt: new Date() }).where(eq(users.id, user.id));

    const session = await createWebSession(user.id);
    writeWebSessionCookie(c, session.session.id, session.cookieSecret);
    clearLegacyWebCookie(c);

    return c.json({
      user: {
        id: user.id,
        username: user.username,
        role: user.role,
        status: user.status,
      },
    });
  } catch (err) {
    console.error('Login error:', err);
    return c.json({ error: { code: 'LOGIN_ERROR', message: '登录失败' } }, 500);
  }
});

/**
 * 验证 token
 * GET /auth/verify
 */
authRoutes.get('/verify', requireAuth, async (c) => {
  const authenticated = await verifyWebSessionCookie(getCookie(c, 'storing_session'));
  if (authenticated) {
    if (authenticated.rotatedCookieSecret) {
      writeWebSessionCookie(c, authenticated.session.id, authenticated.rotatedCookieSecret);
    }
    return c.json({ valid: true, user: authenticated.user });
  }

  const legacyToken = getCookie(c, 'storing_token');
  const upgraded = legacyToken ? await upgradeLegacyWebJwt(legacyToken) : null;
  if (!upgraded) {
    return c.json({ error: { code: 'UNAUTHORIZED', message: '请先登录' } }, 401);
  }

  const [user] = await db
    .select({ id: users.id, username: users.username, role: users.role, status: users.status })
    .from(users)
    .where(eq(users.id, upgraded.session.userId));
  writeWebSessionCookie(c, upgraded.session.id, upgraded.cookieSecret);
  clearLegacyWebCookie(c);
  return c.json({ valid: true, user });
});

/**
 * 获取当前用户信息
 * GET /auth/me
 */
authRoutes.get('/me', requireAuth, async (c) => {
  const user = getCurrentUser(c);
  return c.json({ user });
});

/**
 * 修改密码
 * POST /auth/change-password
 */
authRoutes.post('/change-password', requireAuth, async (c) => {
  try {
    const user = getCurrentUser(c);
    const body = await c.req.json();
    const { currentPassword, newPassword } = body;

    if (!currentPassword || !newPassword) {
      return c.json({ error: { code: 'MISSING_FIELDS', message: '请输入当前密码和新密码' } }, 400);
    }

    if (typeof newPassword !== 'string' || newPassword.length < 12 || newPassword.length > 256) {
      return c.json({ error: { code: 'PASSWORD_INVALID', message: '新密码需为 12 至 256 个字符' } }, 400);
    }

    // 获取用户完整信息
    const [dbUser] = await db
      .select()
      .from(users)
      .where(eq(users.id, user.id));

    if (!dbUser) {
      return c.json({ error: { code: 'USER_NOT_FOUND', message: '用户不存在' } }, 404);
    }

    // 验证当前密码
    const valid = await bcrypt.compare(currentPassword, dbUser.passwordHash);
    if (!valid) {
      return c.json({ error: { code: 'INVALID_PASSWORD', message: '当前密码错误' } }, 401);
    }

    // 更新密码
    const newPasswordHash = await bcrypt.hash(newPassword, PASSWORD_HASH_COST);
    await db
      .update(users)
      .set({ passwordHash: newPasswordHash, updatedAt: new Date() })
      .where(eq(users.id, user.id));
    await revokeMobileSessionsForUser(user.id, 'android');
    await revokeMobileSessionsForUser(user.id, 'browser_extension');
    await revokeMobileSessionsForUser(user.id, 'macos');
    await revokeMobileSessionsForUser(user.id, 'web');

    return c.json({ message: '密码已更新' });
  } catch (err) {
    console.error('Change password error:', err);
    return c.json({ error: { code: 'CHANGE_PASSWORD_ERROR', message: '修改密码失败' } }, 500);
  }
});

/**
 * 登出并清除 HttpOnly 会话 Cookie。
 * POST /auth/logout
 */
authRoutes.post('/logout', async (c) => {
  await revokeWebSessionByCookie(getCookie(c, 'storing_session'));
  deleteCookie(c, 'storing_session', {
    secure: isSecureWebRequest(c),
    sameSite: 'Lax',
    path: '/',
  });
  deleteCookie(c, 'storing_token', {
    secure: isSecureWebRequest(c),
    sameSite: 'Lax',
    path: '/',
  });
  return c.json({ message: '已登出' });
});
/**
 * 管理员：检查启动配置中的管理员账号状态。
 * 不返回密码，仅报告环境密码是否与数据库凭据一致。
 * GET /admin/bootstrap-status
 */
authRoutes.get('/admin/bootstrap-status', requireAdmin, async (c) => {
  const status = await getConfiguredAdminStatus();
  return c.json({
    configured_username: status.configuredUsername,
    account_exists: status.accountExists,
    account_role: status.role,
    account_status: status.status,
    configured_password_matches: status.configuredPasswordMatches,
    updated_at: status.updatedAt,
  });
});

/**
 * 管理员：将启动环境中的 ADMIN_PASSWORD 显式同步到配置管理员账号。
 * POST /admin/bootstrap/reset-password
 */
authRoutes.post('/admin/bootstrap/reset-password', requireAdmin, async (c) => {
  const body = await c.req.json().catch(() => null);
  const parsed = resetConfiguredAdminPasswordSchema.safeParse(body);
  if (!parsed.success) {
    return c.json({ error: { code: 'BAD_REQUEST', message: parsed.error.errors[0]?.message || '参数错误' } }, 400);
  }

  const current = await getConfiguredAdminStatus();
  if (parsed.data.confirm_username !== current.configuredUsername) {
    return c.json({ error: { code: 'CONFIRMATION_MISMATCH', message: '确认用户名与配置中的管理员不一致' } }, 400);
  }

  const result = await resetConfiguredAdminPassword();
  await revokeMobileSessionsForUser(result.user.id);
  return c.json({
    message: result.created ? '已创建并同步配置管理员密码' : '已同步配置管理员密码',
    configured_username: result.user.username,
    account_created: result.created,
  });
});

/**
 * 管理员：查看用户列表
 * GET /admin/users
 */
authRoutes.get('/admin/users', requireAdmin, async (c) => {
  // Drizzle renders bare column names inside scalar subqueries. Keep the outer
  // reference qualified so PostgreSQL correlates each aggregate with its user row.
  const parentUserId = sql.raw('"users"."id"');
  const rows = await db
    .select({
      id: users.id,
      username: users.username,
      role: users.role,
      status: users.status,
      createdAt: users.createdAt,
      updatedAt: users.updatedAt,
      lastLoginAt: users.lastLoginAt,
      mcpClientCount: sql<number>`(SELECT COUNT(*)::int FROM ${mcpClients} WHERE ${mcpClients.ownerUserId} = ${parentUserId})`,
      activeMcpClientCount: sql<number>`(SELECT COUNT(*)::int FROM ${mcpClients} WHERE ${mcpClients.ownerUserId} = ${parentUserId} AND ${mcpClients.enabled} = TRUE)`,
      mcpRequestCount: sql<number>`(SELECT COUNT(*)::int FROM ${mcpRequestLogs} WHERE ${mcpRequestLogs.userId} = ${parentUserId})`,
      lastMcpUsedAt: sql<Date | null>`(SELECT MAX(${mcpRequestLogs.createdAt}) FROM ${mcpRequestLogs} WHERE ${mcpRequestLogs.userId} = ${parentUserId})`,
      inboxCount: sql<number>`(SELECT COUNT(*)::int FROM ${articleMetadata} WHERE ${articleMetadata.userId} = ${parentUserId} AND COALESCE(${articleMetadata.isArchived}, FALSE) = FALSE)`,
      archiveCount: sql<number>`(SELECT COUNT(*)::int FROM ${articleMetadata} WHERE ${articleMetadata.userId} = ${parentUserId} AND ${articleMetadata.isArchived} = TRUE)`,
      favoriteCount: sql<number>`(SELECT COUNT(*)::int FROM ${articleMetadata} WHERE ${articleMetadata.userId} = ${parentUserId} AND ${articleMetadata.isFavorited} = TRUE)`,
    })
    .from(users)
    .orderBy(desc(users.createdAt));

  return c.json({ users: rows.map(serializeUser) });
});

/**
 * 管理员：查看某个用户的连接与最近 MCP 调用。
 * GET /admin/users/:id/activity
 */
authRoutes.get('/admin/users/:id/activity', requireAdmin, async (c) => {
  const id = Number(c.req.param('id'));
  if (!Number.isFinite(id)) return c.json({ error: { code: 'BAD_REQUEST', message: '用户 ID 无效' } }, 400);
  const requestedLimit = Number(c.req.query('limit') || 20);
  const limit = Math.max(1, Math.min(Number.isFinite(requestedLimit) ? requestedLimit : 20, 100));
  const offset = Math.max(0, Number(c.req.query('offset') || 0));

  const [account] = await db.select({
    id: users.id,
    username: users.username,
    role: users.role,
    status: users.status,
    lastLoginAt: users.lastLoginAt,
  }).from(users).where(eq(users.id, id)).limit(1);
  if (!account) return c.json({ error: { code: 'USER_NOT_FOUND', message: '用户不存在' } }, 404);

  const clients = await db.select({
    id: mcpClients.id,
    name: mcpClients.name,
    enabled: mcpClients.enabled,
    scopes: mcpClients.scopes,
    createdAt: mcpClients.createdAt,
    lastUsedAt: mcpClients.lastUsedAt,
  }).from(mcpClients).where(eq(mcpClients.ownerUserId, id)).orderBy(desc(mcpClients.lastUsedAt));

  const [logTotal] = await db.select({ count: sql<number>`COUNT(*)::int` }).from(mcpRequestLogs).where(eq(mcpRequestLogs.userId, id));

  const logs = await db.select({
    id: mcpRequestLogs.id,
    clientId: mcpRequestLogs.clientId,
    clientName: mcpClients.name,
    toolName: mcpRequestLogs.toolName,
    status: mcpRequestLogs.status,
    errorCode: mcpRequestLogs.errorCode,
    durationMs: mcpRequestLogs.durationMs,
    transport: mcpRequestLogs.transport,
    clientAgent: mcpRequestLogs.clientAgent,
    requestMethod: mcpRequestLogs.requestMethod,
    requestPath: mcpRequestLogs.requestPath,
    createdAt: mcpRequestLogs.createdAt,
  }).from(mcpRequestLogs)
    .leftJoin(mcpClients, eq(mcpRequestLogs.clientId, mcpClients.id))
    .where(eq(mcpRequestLogs.userId, id))
    .orderBy(desc(mcpRequestLogs.createdAt))
    .limit(limit)
    .offset(offset);

  return c.json({
    user: {
      id: account.id,
      username: account.username,
      role: account.role,
      status: account.status,
      last_login_at: timestampToIso(account.lastLoginAt),
    },
    clients: clients.map((client) => ({
      id: client.id,
      name: client.name,
      enabled: client.enabled,
      scopes: client.scopes,
      created_at: timestampToIso(client.createdAt),
      last_used_at: timestampToIso(client.lastUsedAt),
    })),
    logs_total: Number(logTotal?.count ?? 0),
    limit,
    offset,
    logs: logs.map((log) => ({
      id: log.id,
      client_id: log.clientId,
      client_name: log.clientName ?? null,
      tool_name: log.toolName,
      status: log.status,
      error_code: log.errorCode,
      duration_ms: log.durationMs,
      transport: log.transport ?? 'unknown',
      client_agent: log.clientAgent ?? null,
      request_method: log.requestMethod ?? null,
      request_path: log.requestPath ?? null,
      created_at: timestampToIso(log.createdAt),
    })),
  });
});


/**
 * 管理员：查看一个用户或服务账号的个人文章库。
 * 该接口故意独立于普通 /articles，避免放宽个人收件箱的隔离条件。
 */
authRoutes.get('/admin/users/:id/articles', requireAdmin, async (c) => {
  const targetUserId = Number(c.req.param('id'));
  if (!Number.isFinite(targetUserId)) return c.json({ error: { code: 'BAD_REQUEST', message: '用户 ID 无效' } }, 400);

  const targetUser = await getAdminTargetUser(targetUserId);
  if (!targetUser) return c.json({ error: { code: 'USER_NOT_FOUND', message: '用户不存在' } }, 404);

  const view = c.req.query('view') || 'inbox';
  const query = c.req.query('q')?.trim() || '';
  const collectedSinceRaw = c.req.query('collected_since');
  const collectedSince = collectedSinceRaw ? new Date(collectedSinceRaw) : null;
  if (collectedSinceRaw && (!collectedSince || Number.isNaN(collectedSince.getTime()))) {
    return c.json({ error: { code: 'BAD_REQUEST', message: 'collected_since 无效' } }, 400);
  }
  const requestedPage = Number(c.req.query('page') || 1);
  const requestedPerPage = Number(c.req.query('perPage') || 20);
  const page = Math.max(1, Number.isFinite(requestedPage) ? requestedPage : 1);
  const perPage = Math.max(1, Math.min(Number.isFinite(requestedPerPage) ? requestedPerPage : 20, 100));
  const conditions = [eq(articleMetadata.userId, targetUserId), getAdminLibraryViewCondition(view)];
  if (collectedSince) conditions.push(gt(articleMetadata.createdAt, collectedSince));
  if (query) {
    const pattern = `%${query.replace(/[\\%_]/g, '\\$&')}%`;
    conditions.push(or(ilike(articles.title, pattern), ilike(articles.originalUrl, pattern))!);
  }
  const whereCondition = and(...conditions);

  const [{ total }] = await db
    .select({ total: count() })
    .from(articleMetadata)
    .innerJoin(articles, eq(articleMetadata.articleId, articles.id))
    .where(whereCondition);

  const rows = await db
    .select({
      id: articles.id,
      title: articles.title,
      author: articles.author,
      source: articles.source,
      originalUrl: articles.originalUrl,
      publishTime: articles.publishTime,
      coverImage: articleMetadata.coverImage,
      sourceType: articleMetadata.sourceType,
      clientId: articleMetadata.clientId,
      clientName: mcpClients.name,
      isFavorited: articleMetadata.isFavorited,
      isArchived: articleMetadata.isArchived,
      aiSummary: articleMetadata.aiSummary,
      createdAt: articleMetadata.createdAt,
      updatedAt: articleMetadata.updatedAt,
    })
    .from(articleMetadata)
    .innerJoin(articles, eq(articleMetadata.articleId, articles.id))
    .leftJoin(mcpClients, eq(articleMetadata.clientId, mcpClients.id))
    .where(whereCondition)
    .orderBy(desc(articleMetadata.createdAt), desc(articleMetadata.id))
    .limit(perPage)
    .offset((page - 1) * perPage);

  return c.json({
    user: { id: targetUser.id, username: targetUser.username, role: targetUser.role, status: targetUser.status },
    page,
    per_page: perPage,
    total: Number(total ?? 0),
    data: rows.map(serializeAdminLibraryArticle),
  });
});

/** 管理员：将用户的一篇文章显式复制到自己的私人收件箱。 */
authRoutes.post('/admin/users/:id/articles/:articleId/copy-to-me', requireAdmin, async (c) => {
  const targetUserId = Number(c.req.param('id'));
  const articleId = Number(c.req.param('articleId'));
  if (!Number.isFinite(targetUserId) || !Number.isFinite(articleId)) return c.json({ error: { code: 'BAD_REQUEST', message: '用户或文章 ID 无效' } }, 400);

  const [source] = await db.select().from(articleMetadata)
    .where(and(eq(articleMetadata.userId, targetUserId), eq(articleMetadata.articleId, articleId)))
    .limit(1);
  if (!source) return c.json({ error: { code: 'ARTICLE_NOT_FOUND', message: '该文章不属于目标用户' } }, 404);

  const actorUserId = getCurrentUser(c).id as number;
  const [existing] = await db.select({ id: articleMetadata.id }).from(articleMetadata)
    .where(and(eq(articleMetadata.userId, actorUserId), eq(articleMetadata.articleId, articleId)))
    .limit(1);

  let created = false;
  if (!existing) {
    await db.insert(articleMetadata).values({
      articleId,
      userId: actorUserId,
      sourceType: 'admin-copy',
      contentMd: source.contentMd,
      contentHtml: source.contentHtml,
      contentHtmlMobile: source.contentHtmlMobile,
      coverImage: source.coverImage,
      aiSummary: source.aiSummary,
      aiCategory: source.aiCategory,
      aiTags: source.aiTags,
      isFavorited: false,
      isArchived: false,
    });
    created = true;
  }

  await writeAdminAudit({
    actorUserId,
    targetUserId,
    articleId,
    action: 'article_copied_to_admin',
    detail: { created },
  });
  return c.json({ article_id: articleId, copied_to_user_id: actorUserId, created });
});

/** 管理员：在目标用户的数据空间内重新生成 AI 摘要与标签。 */
authRoutes.post('/admin/users/:id/articles/:articleId/regenerate-ai', requireAdmin, async (c) => {
  const targetUserId = Number(c.req.param('id'));
  const articleId = Number(c.req.param('articleId'));
  if (!Number.isFinite(targetUserId) || !Number.isFinite(articleId)) return c.json({ error: { code: 'BAD_REQUEST', message: '用户或文章 ID 无效' } }, 400);

  const [source] = await db.select({ id: articleMetadata.id }).from(articleMetadata)
    .where(and(eq(articleMetadata.userId, targetUserId), eq(articleMetadata.articleId, articleId)))
    .limit(1);
  if (!source) return c.json({ error: { code: 'ARTICLE_NOT_FOUND', message: '该文章不属于目标用户' } }, 404);

  await generateSummaryAndTags(articleId, targetUserId);
  await writeAdminAudit({
    actorUserId: getCurrentUser(c).id,
    targetUserId,
    articleId,
    action: 'article_ai_regenerated',
  });
  return c.json({ article_id: articleId, user_id: targetUserId, regenerated: true });
});

/**
 * 管理员：仅删除目标用户的私有元数据，不会删除其他用户或全局 articles 内容。
 */
authRoutes.delete('/admin/users/:id/articles/:articleId', requireAdmin, async (c) => {
  const targetUserId = Number(c.req.param('id'));
  const articleId = Number(c.req.param('articleId'));
  if (!Number.isFinite(targetUserId) || !Number.isFinite(articleId)) return c.json({ error: { code: 'BAD_REQUEST', message: '用户或文章 ID 无效' } }, 400);

  const [source] = await db.select({ id: articleMetadata.id, sourceType: articleMetadata.sourceType }).from(articleMetadata)
    .where(and(eq(articleMetadata.userId, targetUserId), eq(articleMetadata.articleId, articleId)))
    .limit(1);
  if (!source) return c.json({ error: { code: 'ARTICLE_NOT_FOUND', message: '该文章不属于目标用户' } }, 404);

  await db.delete(articleMetadata).where(and(eq(articleMetadata.userId, targetUserId), eq(articleMetadata.articleId, articleId)));
  await writeAdminAudit({
    actorUserId: getCurrentUser(c).id,
    targetUserId,
    articleId,
    action: 'article_metadata_deleted',
    detail: { source_type: source.sourceType },
  });
  return c.json({ article_id: articleId, user_id: targetUserId, deleted: true, scope: 'metadata' });
});

/** 管理员：回收站——列出所有被软删除的文章。 */
authRoutes.get('/admin/trash', requireAdmin, async (c) => {
  const rows = await db
    .select({
      article_id: articles.id,
      title: articles.title,
      source: articles.source,
      author: articles.author,
      cover_image: articles.coverImage,
      user_id: articleMetadata.userId,
      username: sql<string | null>`(SELECT "username" FROM "users" WHERE "id" = ${articleMetadata.userId})`,
      source_type: articleMetadata.sourceType,
      deleted_at: articleMetadata.updatedAt,
      ai_summary: articleMetadata.aiSummary,
      content_preview: sql<string | null>`left(${articles.contentMarkdown}, 2000)`,
    })
    .from(articles)
    .innerJoin(articleMetadata, eq(articleMetadata.articleId, articles.id))
    .where(eq(articleMetadata.isDeleted, true))
    .orderBy(desc(articleMetadata.updatedAt));

  return c.json({ items: rows, total: rows.length });
});

/** 管理员：恢复回收站文章（清除该文章全部用户的删除标记）。 */
authRoutes.post('/admin/trash/:articleId/restore', requireAdmin, async (c) => {
  const articleId = Number(c.req.param('articleId'));
  if (!Number.isFinite(articleId) || articleId <= 0) return c.json({ error: { code: 'BAD_REQUEST', message: '文章 ID 无效' } }, 400);

  const restored = await db
    .update(articleMetadata)
    .set({ isDeleted: false, updatedAt: new Date() })
    .where(and(eq(articleMetadata.articleId, articleId), eq(articleMetadata.isDeleted, true)))
    .returning({ userId: articleMetadata.userId });
  if (restored.length === 0) return c.json({ error: { code: 'NOT_FOUND', message: '回收站中没有这篇文章' } }, 404);

  await writeAdminAudit({
    actorUserId: getCurrentUser(c).id,
    articleId,
    action: 'article_restored',
    detail: { restored_users: restored.length },
  });
  return c.json({ article_id: articleId, restored_users: restored.length });
});

/** 管理员：一键清空已删除文章。逐项事务执行，返回成功与失败明细。 */
authRoutes.delete('/admin/trash', requireAdmin, async (c) => {
  const result = await clearAdminTrash(getCurrentUser(c).id);
  return c.json(serializeAdminTrashBulkResult(result));
});

/** 管理员：一键清空孤儿文章。并发领养过的条目会作为失败项返回，不会误删。 */
authRoutes.delete('/admin/trash/orphans', requireAdmin, async (c) => {
  const result = await clearAdminTrashOrphans(getCurrentUser(c).id);
  return c.json(serializeAdminTrashBulkResult(result));
});

/** 管理员：彻底删除回收站文章（物理删除元数据与原始文章，不可恢复）。 */
authRoutes.delete('/admin/trash/:articleId', requireAdmin, async (c) => {
  const articleId = Number(c.req.param('articleId'));
  if (!Number.isFinite(articleId) || articleId <= 0) return c.json({ error: { code: 'BAD_REQUEST', message: '文章 ID 无效' } }, 400);

  const purged = await db.transaction(async (purgeTx) => {
    const [purgingArticle] = await purgeTx
      .select({ title: articles.title })
      .from(articles)
      .where(eq(articles.id, articleId))
      .limit(1);
    if (!purgingArticle) return false;

    // 解除任务与审计对文章的外键引用（保留历史），再执行物理删除；
    // article_id 与标题写入本次审计 detail，便于事后追溯。
    await purgeTx.update(collectJobs).set({ articleId: null }).where(eq(collectJobs.articleId, articleId));
    await purgeTx.update(adminAuditLogs).set({ articleId: null }).where(eq(adminAuditLogs.articleId, articleId));
    await purgeTx.update(wechatImportJobs).set({ articleId: null }).where(eq(wechatImportJobs.articleId, articleId));
    await writeAdminAudit({
      actorUserId: getCurrentUser(c).id,
      articleId: null,
      action: 'article_purged',
      detail: { article_id: articleId, title: purgingArticle.title ?? null },
    }, purgeTx);

    await purgeTx.delete(articleMetadata).where(eq(articleMetadata.articleId, articleId));
    await purgeTx.delete(articles).where(eq(articles.id, articleId));
    return true;
  });
  if (!purged) return c.json({ error: { code: 'NOT_FOUND', message: '回收站中没有这篇文章' } }, 404);
  return c.json({ article_id: articleId, deleted: true, scope: 'permanent' });
});

/** 管理员：孤儿文章——原始文章存在，但没有任何用户的元数据记录，所有端均不可见。 */
authRoutes.get('/admin/trash/orphans', requireAdmin, async (c) => {
  const rows = await db
    .select({
      article_id: articles.id,
      title: articles.title,
      source: articles.source,
      author: articles.author,
      cover_image: articles.coverImage,
      source_type: sql<string | null>`${articles.content} ->> 'platform'`,
      created_at: articles.createdAt,
      updated_at: articles.updatedAt,
      content_preview: sql<string | null>`left(${articles.contentMarkdown}, 2000)`,
    })
    .from(articles)
    .leftJoin(articleMetadata, eq(articleMetadata.articleId, articles.id))
    .where(isNull(articleMetadata.id))
    .orderBy(desc(articles.updatedAt))
    .limit(200);

  return c.json({ items: rows, total: rows.length });
});

/** 管理员：领养孤儿文章（为其创建管理员自己的元数据记录，恢复可见）。 */
authRoutes.post('/admin/trash/:articleId/adopt', requireAdmin, async (c) => {
  const articleId = Number(c.req.param('articleId'));
  if (!Number.isFinite(articleId) || articleId <= 0) return c.json({ error: { code: 'BAD_REQUEST', message: '文章 ID 无效' } }, 400);

  const actorUserId = getCurrentUser(c).id;
  const [article] = await db.select({ id: articles.id }).from(articles).where(eq(articles.id, articleId)).limit(1);
  if (!article) return c.json({ error: { code: 'NOT_FOUND', message: '文章不存在' } }, 404);

  const [existing] = await db
    .select({ id: articleMetadata.id })
    .from(articleMetadata)
    .where(and(eq(articleMetadata.articleId, articleId), eq(articleMetadata.userId, actorUserId)))
    .limit(1);
  if (existing) return c.json({ error: { code: 'ALREADY_ADOPTED', message: '该文章已在你的资料库中' } }, 409);

  await db.insert(articleMetadata).values({
    articleId,
    userId: actorUserId,
    sourceType: 'orphan_adopted',
    isFavorited: false,
    isArchived: false,
    coverVersion: 0,
  });
  await writeAdminAudit({
    actorUserId,
    articleId,
    action: 'orphan_adopted',
  });
  return c.json({ article_id: articleId, adopted: true, user_id: actorUserId });
});

/** 管理员：查看跨用户管理行为审计记录。 */
authRoutes.get('/admin/audit-logs', requireAdmin, async (c) => {
  const targetUserParam = c.req.query('target_user_id');
  const targetUserId = targetUserParam ? Number(targetUserParam) : null;
  if (targetUserParam && !Number.isFinite(targetUserId)) return c.json({ error: { code: 'BAD_REQUEST', message: 'target_user_id 无效' } }, 400);
  const requestedLimit = Number(c.req.query('limit') || 50);
  const limit = Math.max(1, Math.min(Number.isFinite(requestedLimit) ? requestedLimit : 50, 100));
  const offset = Math.max(0, Number(c.req.query('offset') || 0));
  const whereCondition = targetUserId ? eq(adminAuditLogs.targetUserId, targetUserId) : undefined;

  const [totalRow] = await db.select({ total: count() }).from(adminAuditLogs).where(whereCondition);
  const rows = await db.select({
    id: adminAuditLogs.id,
    actorUserId: adminAuditLogs.actorUserId,
    targetUserId: adminAuditLogs.targetUserId,
    articleId: adminAuditLogs.articleId,
    action: adminAuditLogs.action,
    detail: adminAuditLogs.detail,
    createdAt: adminAuditLogs.createdAt,
    actorUsername: sql<string | null>`(SELECT "username" FROM "users" WHERE "id" = ${adminAuditLogs.actorUserId})`,
    targetUsername: sql<string | null>`(SELECT "username" FROM "users" WHERE "id" = ${adminAuditLogs.targetUserId})`,
    articleTitle: sql<string | null>`(SELECT "title" FROM "articles" WHERE "id" = ${adminAuditLogs.articleId})`,
  }).from(adminAuditLogs).where(whereCondition).orderBy(desc(adminAuditLogs.createdAt), desc(adminAuditLogs.id)).limit(limit).offset(offset);

  return c.json({
    total: Number(totalRow?.total ?? 0),
    limit,
    offset,
    logs: rows.map((row) => ({
      id: row.id,
      actor_user_id: row.actorUserId,
      actor_username: row.actorUsername,
      target_user_id: row.targetUserId,
      target_username: row.targetUsername,
      article_id: row.articleId,
      article_title: row.articleTitle,
      action: row.action,
      detail: row.detail ?? null,
      created_at: timestampToIso(row.createdAt),
    })),
  });
});

/**
 * 管理员：创建用户或 service owner
 * POST /admin/users
 */
authRoutes.post('/admin/users', requireAdmin, async (c) => {
  const body = await c.req.json().catch(() => null);
  const parsed = adminCreateUserSchema.safeParse(body);
  if (!parsed.success) {
    return c.json({ error: { code: 'BAD_REQUEST', message: parsed.error.errors[0]?.message || '参数错误' } }, 400);
  }

  const [existing] = await db.select({ id: users.id }).from(users).where(eq(users.username, parsed.data.username)).limit(1);
  if (existing) {
    return c.json({ error: { code: 'USER_EXISTS', message: '用户名已存在' } }, 409);
  }

  const passwordHash = await bcrypt.hash(parsed.data.password, 10);
  const [created] = await db.insert(users).values({
    username: parsed.data.username,
    passwordHash,
    role: parsed.data.role,
    status: parsed.data.status,
  }).returning();

  return c.json({ user: serializeUser(created) }, 201);
});

/**
 * 管理员：更新用户角色、状态或重置密码
 * PATCH /admin/users/:id
 */
authRoutes.patch('/admin/users/:id', requireAdmin, async (c) => {
  const id = Number(c.req.param('id'));
  if (!Number.isFinite(id)) return c.json({ error: { code: 'BAD_REQUEST', message: '用户 ID 无效' } }, 400);

  const body = await c.req.json().catch(() => null);
  const parsed = adminUpdateUserSchema.safeParse(body);
  if (!parsed.success) {
    return c.json({ error: { code: 'BAD_REQUEST', message: parsed.error.errors[0]?.message || '参数错误' } }, 400);
  }

  const [existing] = await db.select().from(users).where(eq(users.id, id)).limit(1);
  if (!existing) return c.json({ error: { code: 'USER_NOT_FOUND', message: '用户不存在' } }, 404);

  const currentUser = getCurrentUser(c);
  const configuredAdmin = await getConfiguredAdminStatus();
  if (existing.role === 'admin' && parsed.data.status === 'disabled') {
    return c.json({ error: { code: 'ADMIN_DISABLE_FORBIDDEN', message: '管理员账号受保护，不能被禁用' } }, 409);
  }
  if (existing.role === 'admin' && parsed.data.role !== undefined && parsed.data.role !== 'admin') {
    return c.json({ error: { code: 'ADMIN_ROLE_CHANGE_FORBIDDEN', message: '管理员账号受保护，不能降级为其他角色' } }, 409);
  }
  if (existing.id === currentUser.id && parsed.data.status === 'disabled') {
    return c.json({ error: { code: 'SELF_DISABLE_FORBIDDEN', message: '不能在当前登录会话中禁用自己' } }, 409);
  }
  if (existing.username === configuredAdmin.configuredUsername && parsed.data.username && parsed.data.username !== existing.username) {
    return c.json({ error: { code: 'CONFIGURED_ADMIN_USERNAME_PROTECTED', message: '启动配置管理员的用户名不能在此修改' } }, 409);
  }

  if (parsed.data.username !== undefined && parsed.data.username !== existing.username) {
    const [duplicate] = await db.select({ id: users.id }).from(users).where(eq(users.username, parsed.data.username)).limit(1);
    if (duplicate) return c.json({ error: { code: 'USER_EXISTS', message: '用户名已存在' } }, 409);
  }

  const values: Partial<typeof users.$inferInsert> = { updatedAt: new Date() };
  if (parsed.data.username !== undefined) values.username = parsed.data.username;
  if (parsed.data.role !== undefined) values.role = parsed.data.role;
  if (parsed.data.status !== undefined) values.status = parsed.data.status;
  if (parsed.data.password !== undefined) values.passwordHash = await bcrypt.hash(parsed.data.password, 10);

  const [updated] = await db.update(users).set(values).where(eq(users.id, id)).returning();
  if (parsed.data.password !== undefined || parsed.data.status === 'disabled') await revokeMobileSessionsForUser(id);
  return c.json({ user: serializeUser(updated) });
});

/**
 * 管理员：永久删除非管理员用户及其私有数据。
 * 全局 articles 与历史采集/MCP 请求记录保留；后两者会脱敏为无归属记录。
 */
authRoutes.delete('/admin/users/:id', requireAdmin, async (c) => {
  const id = Number(c.req.param('id'));
  if (!Number.isFinite(id)) return c.json({ error: { code: 'BAD_REQUEST', message: '用户 ID 无效' } }, 400);

  const body = await c.req.json().catch(() => null);
  const parsed = adminDeleteUserSchema.safeParse(body);
  if (!parsed.success) {
    return c.json({ error: { code: 'BAD_REQUEST', message: parsed.error.errors[0]?.message || '参数错误' } }, 400);
  }

  const currentUser = getCurrentUser(c);
  const result = await db.transaction(async (tx) => {
    // 锁定目标行并在事务内重新校验，避免并发改名、提权后仍按旧状态删除。
    const [existing] = await tx.select().from(users).where(eq(users.id, id)).for('update').limit(1);
    if (!existing) return { outcome: 'not_found' as const };
    if (parsed.data.confirm_username !== existing.username) return { outcome: 'confirmation_mismatch' as const };
    if (existing.id === currentUser.id) return { outcome: 'self_forbidden' as const };
    if (existing.role === 'admin') return { outcome: 'admin_forbidden' as const };

    const [[metadataRow], [mcpClientRow], [activeSessionRow], [mobileSessionRow], clientRows] = await Promise.all([
      tx.select({ total: count() }).from(articleMetadata).where(eq(articleMetadata.userId, id)),
      tx.select({ total: count() }).from(mcpClients).where(eq(mcpClients.ownerUserId, id)),
      tx.select({ total: count() }).from(mobileSessions).where(and(
        eq(mobileSessions.userId, id),
        isNull(mobileSessions.revokedAt),
        gt(mobileSessions.expiresAt, new Date()),
      )),
      tx.select({ total: count() }).from(mobileSessions).where(eq(mobileSessions.userId, id)),
      tx.select({ id: mcpClients.id }).from(mcpClients).where(eq(mcpClients.ownerUserId, id)),
    ]);
    const clientIds = clientRows.map((client) => client.id);
    const relatedJobCondition = clientIds.length > 0
      ? or(eq(collectJobs.userId, id), inArray(collectJobs.clientId, clientIds))
      : eq(collectJobs.userId, id);
    const relatedMcpLogCondition = clientIds.length > 0
      ? or(eq(mcpRequestLogs.userId, id), inArray(mcpRequestLogs.clientId, clientIds))
      : eq(mcpRequestLogs.userId, id);

    const [[collectJobRow], [mcpRequestLogRow], [adminAuditLogRow]] = await Promise.all([
      tx.select({ total: count() }).from(collectJobs).where(relatedJobCondition),
      tx.select({ total: count() }).from(mcpRequestLogs).where(relatedMcpLogCondition),
      tx.select({ total: count() }).from(adminAuditLogs).where(eq(adminAuditLogs.targetUserId, id)),
    ]);

    // 先解除所有外键引用，再删除账号与其私有资料库数据。
    await tx.update(adminAuditLogs).set({
      targetUserId: null,
      detail: sql`COALESCE(${adminAuditLogs.detail}, '{}'::jsonb) || jsonb_build_object(
        'deleted_user_id', ${id}::integer,
        'deleted_username', ${existing.username}::text,
        'anonymized_by', 'user_deleted'::text
      )`,
    }).where(eq(adminAuditLogs.targetUserId, id));
    await tx.update(collectJobs).set({ userId: null, clientId: null, ownerDeleted: true, updatedAt: new Date() }).where(relatedJobCondition);
    await tx.update(mcpRequestLogs).set({ userId: null, clientId: null }).where(relatedMcpLogCondition);
    await tx.delete(mobileSessions).where(eq(mobileSessions.userId, id));
    await tx.delete(articleMetadata).where(eq(articleMetadata.userId, id));
    await tx.delete(mcpClients).where(eq(mcpClients.ownerUserId, id));
    await tx.delete(users).where(eq(users.id, id));

    const cleanup = {
      // 保留 Android 已发布版本使用的字段，避免服务端升级后响应解析失败。
      article_metadata: Number(metadataRow?.total ?? 0),
      collect_jobs: Number(collectJobRow?.total ?? 0),
      mobile_sessions: Number(mobileSessionRow?.total ?? 0),
      mcp_clients: Number(mcpClientRow?.total ?? 0),
      mcp_request_logs_anonymized: Number(mcpRequestLogRow?.total ?? 0),
      admin_audit_logs_anonymized: Number(adminAuditLogRow?.total ?? 0),
      // Web 管理端展示的精确清理摘要。
      deleted_user_id: existing.id,
      deleted_username: existing.username,
      deleted_role: existing.role,
      deleted_metadata_count: Number(metadataRow?.total ?? 0),
      deleted_mcp_client_count: Number(mcpClientRow?.total ?? 0),
      deleted_active_session_count: Number(activeSessionRow?.total ?? 0),
    };
    await tx.insert(adminAuditLogs).values({
      actorUserId: currentUser.id,
      targetUserId: null,
      action: 'user_deleted',
      detail: {
        deleted_user_id: existing.id,
        deleted_username: existing.username,
        cleanup,
      },
    });
    return {
      outcome: 'deleted' as const,
      user: { id: existing.id, username: existing.username, role: existing.role },
      cleanup,
    };
  });

  if (result.outcome === 'not_found') return c.json({ error: { code: 'USER_NOT_FOUND', message: '用户不存在' } }, 404);
  if (result.outcome === 'confirmation_mismatch') return c.json({ error: { code: 'DELETE_CONFIRMATION_MISMATCH', message: '确认用户名与目标用户不一致' } }, 409);
  if (result.outcome === 'self_forbidden') return c.json({ error: { code: 'SELF_DELETE_FORBIDDEN', message: '不能删除当前登录用户' } }, 409);
  if (result.outcome === 'admin_forbidden') return c.json({ error: { code: 'ADMIN_DELETE_FORBIDDEN', message: '管理员账号受保护，不能删除' } }, 409);

  return c.json({
    deleted: true,
    user_id: result.user.id,
    username: result.user.username,
    user: result.user,
    cleanup: result.cleanup,
  });
});
