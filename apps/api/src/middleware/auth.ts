import { Context, Next } from 'hono';
import { createRequire } from 'module';
import { getCookie, setCookie } from 'hono/cookie';
const require = createRequire(import.meta.url);
const jwt = require('jsonwebtoken');
import { db } from '../db/index.js';
import { users } from '../db/schema.js';
import { eq, and } from 'drizzle-orm';
import { isAllowedBrowserExtensionOrigin } from '../services/browser-extension-origin.service.js';
import { mobileSessions } from '../db/schema.js';
import type { ClientSessionType } from '../services/mobile-session.service.js';
import { formatWebSessionCookie, getRequiredJwtSecret, verifyWebSessionCookie } from '../services/web-session.service.js';

const WEB_SESSION_COOKIE_MAX_AGE = 365 * 24 * 60 * 60;

const JWT_SECRET = getRequiredJwtSecret();

function getRequestToken(c: Context) {
  const authHeader = c.req.header('Authorization');
  if (authHeader?.startsWith('Bearer ')) return authHeader.slice('Bearer '.length).trim();
  return getCookie(c, 'storing_token') || getCookie(c, 'storing_session');
}

function cookieAuthAllowedOrigins() {
  return (process.env.APP_ORIGIN || 'http://localhost:1050')
    .split(',')
    .map((origin) => origin.trim())
    .filter(Boolean);
}

export async function requireCsrfProtection(c: Context, next: Next) {
  if (['GET', 'HEAD', 'OPTIONS'].includes(c.req.method)) return next();
  if (c.req.header('Authorization')?.startsWith('Bearer ')) return next();
  if (!getCookie(c, 'storing_token') && !getCookie(c, 'storing_session')) return next();

  const origin = c.req.header('Origin');
  const fetchSite = c.req.header('Sec-Fetch-Site');
  const originAllowed = Boolean(origin && cookieAuthAllowedOrigins().includes(origin));
  const extensionOriginAllowed = isAllowedBrowserExtensionOrigin(origin, process.env.BROWSER_EXTENSION_ALLOWED_ORIGINS);
  // Browsers protect Sec-Fetch-* headers from script modification. Accept an
  // explicitly same-origin navigation even when a reverse-proxy deployment did
  // not inject APP_ORIGIN into the container, while still rejecting cross-site
  // cookie-authenticated writes.
  const sameOriginBrowserRequest = fetchSite === 'same-origin';
  if (!(originAllowed || extensionOriginAllowed || sameOriginBrowserRequest)) {
    return c.json({ error: { code: 'CSRF_FORBIDDEN', message: '请求来源无效' } }, 403);
  }
  await next();
}

/**
 * 验证 JWT token 并返回用户信息
 */
function verifyToken(token: string) {
  try {
    const payload = jwt.verify(token, JWT_SECRET) as { userId: number };
    if (!payload || !payload.userId) return null;
    return payload.userId;
  } catch {
    return null;
  }
}

type ClientTokenPayload = {
  userId: number;
  sessionId: string;
  client: ClientSessionType;
};

const clientSessionTypes: ClientSessionType[] = ['android', 'browser_extension', 'macos'];

function verifyClientToken(token: string): ClientTokenPayload | null {
  try {
    const payload = jwt.verify(token, JWT_SECRET) as Partial<ClientTokenPayload>;
    if (
      !payload
      || typeof payload.userId !== 'number'
      || !payload.userId
      || typeof payload.sessionId !== 'string'
      || !payload.sessionId
      || !clientSessionTypes.includes(payload.client as ClientSessionType)
    ) {
      return null;
    }
    return payload as ClientTokenPayload;
  } catch {
    return null;
  }
}

type ClientSessionState = 'active' | 'expired' | 'revoked' | 'missing';

function clientSessionErrorResponse(c: Context, state: Exclude<ClientSessionState, 'active'>) {
  if (state === 'expired') {
    return c.json({ error: { code: 'SESSION_EXPIRED', message: '登录会话已过期，请重新登录' } }, 401);
  }
  if (state === 'revoked') {
    return c.json({ error: { code: 'SESSION_REVOKED', message: '登录会话已撤销，请重新登录' } }, 401);
  }
  return c.json({ error: { code: 'INVALID_TOKEN', message: 'Token 无效或已过期' } }, 401);
}

async function getSessionFailureReason(payload: ClientTokenPayload): Promise<ClientSessionState> {
  const [session] = await db
    .select({ id: mobileSessions.id, revokedAt: mobileSessions.revokedAt, expiresAt: mobileSessions.expiresAt, absoluteExpiresAt: mobileSessions.absoluteExpiresAt })
    .from(mobileSessions)
    // 不提前过滤 revoked/expired，否则永远无法返回精确的 SESSION_REVOKED/SESSION_EXPIRED。
    .where(and(
      eq(mobileSessions.id, payload.sessionId),
      eq(mobileSessions.userId, payload.userId),
      eq(mobileSessions.clientType, payload.client),
    ))
    .limit(1);
  if (!session) return 'missing';
  const now = new Date();
  if (session.revokedAt) return 'revoked';
  if (session.expiresAt <= now || session.absoluteExpiresAt <= now) return 'expired';
  return 'active';
}

async function authenticateWebSession(c: Context) {
  const authenticated = await verifyWebSessionCookie(getCookie(c, 'storing_session'));
  if (!authenticated) return false;
  if (authenticated.rotatedCookieSecret) {
    setCookie(c, 'storing_session', formatWebSessionCookie(authenticated.session.id, authenticated.rotatedCookieSecret), {
      httpOnly: true,
      secure: process.env.NODE_ENV === 'production',
      sameSite: 'Lax',
      path: '/',
      maxAge: WEB_SESSION_COOKIE_MAX_AGE,
    });
  }
  c.set('user', authenticated.user);
  return true;
}

/**
 * 必须登录的中间件
 */
export async function requireAuth(c: Context, next: Next) {
  if (await authenticateWebSession(c)) return next();
  const token = getRequestToken(c);

  if (!token) {
    return c.json({ error: { code: 'UNAUTHORIZED', message: '请先登录' } }, 401);
  }

  const userId = verifyToken(token);
  const clientPayload = verifyClientToken(token);
  if (clientPayload) {
    const state = await getSessionFailureReason(clientPayload);
    if (state !== 'active') return clientSessionErrorResponse(c, state);
  }
  if (!userId) {
    return c.json({ error: { code: 'INVALID_TOKEN', message: 'Token 无效或已过期' } }, 401);
  }

  const [user] = await db
    .select({ id: users.id, username: users.username, role: users.role, status: users.status })
    .from(users)
    .where(eq(users.id, userId));

  if (!user) {
    return c.json({ error: { code: 'INVALID_TOKEN', message: 'Token 无效或已过期' } }, 401);
  }

  if (user.status !== 'active') {
    return c.json({ error: { code: 'USER_DISABLED', message: '用户已禁用' } }, 403);
  }

  c.set('user', user);
  await next();
}

/**
 * 可选登录的中间件
 * 提取用户信息但不强制要求登录
 */
export async function optionalAuth(c: Context, next: Next) {
  if (await authenticateWebSession(c)) return next();
  const token = getRequestToken(c);
  // 只对客户端 Bearer 令牌做 401 挑战；过期 Cookie 继续按游客访问公开内容。
  const hasBearerAuthorization = c.req.header('Authorization')?.startsWith('Bearer ') === true;

  if (token && hasBearerAuthorization) {
    const clientPayload = verifyClientToken(token);
    const clientSessionState = clientPayload
      ? await getSessionFailureReason(clientPayload)
      : null;
    if (clientSessionState && clientSessionState !== 'active') {
      return clientSessionErrorResponse(c, clientSessionState);
    }
    const userId = verifyToken(token);
    if (!userId) {
      return c.json({ error: { code: 'INVALID_TOKEN', message: 'Token 无效或已过期' } }, 401);
    }
    const [user] = await db
      .select({ id: users.id, username: users.username, role: users.role, status: users.status })
      .from(users)
      .where(eq(users.id, userId));
    if (!user) {
      return c.json({ error: { code: 'INVALID_TOKEN', message: 'Token 无效或已过期' } }, 401);
    }
    if (user.status !== 'active') {
      return c.json({ error: { code: 'USER_DISABLED', message: '用户已禁用' } }, 403);
    }
    c.set('user', user);
  }

  await next();
}



/**
 * 必须为管理员的中间件
 */
export async function requireAdmin(c: Context, next: Next) {
  if (await authenticateWebSession(c)) {
    // Web Cookie 会话同样必须校验角色：普通注册用户绝不能凭 Cookie 越权访问 /admin/*。
    const webUser = getCurrentUser(c);
    if (webUser?.role !== 'admin') {
      return c.json({ error: { code: 'ADMIN_REQUIRED', message: '需要管理员权限' } }, 403);
    }
    return next();
  }
  const token = getRequestToken(c);

  if (!token) {
    return c.json({ error: { code: 'UNAUTHORIZED', message: '请先登录' } }, 401);
  }

  const userId = verifyToken(token);
  const clientPayload = verifyClientToken(token);
  if (clientPayload) {
    const state = await getSessionFailureReason(clientPayload);
    if (state !== 'active') return clientSessionErrorResponse(c, state);
  }
  if (!userId) {
    return c.json({ error: { code: 'INVALID_TOKEN', message: 'Token 无效或已过期' } }, 401);
  }

  const [user] = await db
    .select({ id: users.id, username: users.username, role: users.role, status: users.status })
    .from(users)
    .where(eq(users.id, userId));

  if (!user) {
    return c.json({ error: { code: 'INVALID_TOKEN', message: 'Token 无效或已过期' } }, 401);
  }

  if (user.status !== 'active') {
    return c.json({ error: { code: 'USER_DISABLED', message: '用户已禁用' } }, 403);
  }

  if (user.role !== 'admin') {
    return c.json({ error: { code: 'ADMIN_REQUIRED', message: '需要管理员权限' } }, 403);
  }

  c.set('user', user);
  await next();
}

/**
 * 获取当前登录用户
 */
export function getCurrentUser(c: Context) {
  return c.get('user');
}

/**
 * 检查是否已登录
 */
export function isAuthenticated(c: Context) {
  return !!c.get('user');
}

/** Short-lived access token for a revocable client refresh session. */
export function generateClientAccessToken(userId: number, sessionId: string, client: ClientSessionType) {
  return jwt.sign({ userId, sessionId, client }, JWT_SECRET, { expiresIn: '30m' });
}

/** Short-lived access token for a revocable native mobile refresh session. */
export function generateMobileAccessToken(userId: number, sessionId: string) {
  return generateClientAccessToken(userId, sessionId, 'android');
}

/** 为 macOS 客户端生成短时访问令牌。 */
export function generateMacOSAccessToken(userId: number, sessionId: string) {
  return generateClientAccessToken(userId, sessionId, 'macos');
}

/** 只允许指定客户端类型的可撤销 Bearer 会话访问。 */
export function createClientSessionAuth(expectedClient: ClientSessionType) {
  return async function requireClientSession(c: Context, next: Next) {
    const token = getRequestToken(c);
    if (!token) {
      return c.json({ error: { code: 'UNAUTHORIZED', message: '请先登录' } }, 401);
    }

    const payload = verifyClientToken(token);
    if (!payload || payload.client !== expectedClient) {
      return c.json({ error: { code: 'SESSION_REVOKED', message: '登录会话已撤销，请重新登录' } }, 401);
    }
    const state = await getSessionFailureReason(payload);
    if (state !== 'active') {
      return clientSessionErrorResponse(c, state);
    }

    const [user] = await db
      .select({ id: users.id, username: users.username, role: users.role, status: users.status })
      .from(users)
      .where(eq(users.id, payload.userId));
    if (!user) {
      return c.json({ error: { code: 'INVALID_TOKEN', message: 'Token 无效或已过期' } }, 401);
    }
    if (user.status !== 'active') {
      return c.json({ error: { code: 'USER_DISABLED', message: '用户已禁用' } }, 403);
    }

    c.set('user', user);
    await next();
  };
}

export const requireAndroidAuth = createClientSessionAuth('android');
export const requireExtensionAuth = createClientSessionAuth('browser_extension');
export const requireMacOSAuth = createClientSessionAuth('macos');
