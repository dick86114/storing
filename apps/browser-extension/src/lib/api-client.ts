export type ExtensionDevice = {
  deviceId: string;
  deviceName: string;
  appVersion: string;
};

export type ExtensionUser = {
  id: number;
  username: string;
  role?: string;
  status?: string;
};

export type ExtensionSession = {
  apiBase: string;
  accessToken: string;
  refreshToken: string;
  device: ExtensionDevice;
  user: ExtensionUser;
};

export type SessionStore = {
  get(): Promise<ExtensionSession | null>;
  set(session: ExtensionSession): Promise<void>;
  clear(): Promise<void>;
};

type AuthResponse = {
  access_token: string;
  refresh_token: string;
  user: ExtensionUser;
};

export type CollectJob = {
  id: number;
  status: string;
  stage: string;
  title?: string | null;
  articleId?: number | null;
};

export class ExtensionApiError extends Error {
  constructor(message: string, readonly status?: number) {
    super(message);
    this.name = 'ExtensionApiError';
  }
}

export class ExtensionAuthError extends ExtensionApiError {
  constructor(message = '登录已失效，请重新连接乾坤戒') {
    super(message, 401);
    this.name = 'ExtensionAuthError';
  }
}

function endpoint(apiBase: string, path: string) {
  return `${apiBase.replace(/\/$/, '')}${path}`;
}

async function errorMessage(response: Response) {
  const body = await response.json().catch(() => null) as { error?: { message?: string } } | null;
  return body?.error?.message || `请求失败（${response.status}）`;
}

/** 所有请求默认 15s 超时，避免 SW 被回收/离线时按钮永久卡死。 */
const REQUEST_TIMEOUT_MS = 15_000;

/**
 * 并发 401 时只应刷新一次。多个请求同时收到 401 时共享同一个刷新 Promise，
 * 否则会并发轮转 refresh token，后到的刷新会因 token 已被作废而把用户踢下线。
 */
const inFlightRefresh = new Map<string, Promise<ExtensionSession | null>>();

export class ExtensionApiClient {
  constructor(private readonly store: SessionStore, private readonly fetchImpl: typeof fetch = fetch) {}

  private callFetch(input: RequestInfo | URL, init?: RequestInit) {
    const timeout = AbortSignal.timeout(REQUEST_TIMEOUT_MS);
    const signal = init?.signal ? AbortSignal.any([timeout, init.signal]) : timeout;
    return this.fetchImpl.call(globalThis, input, { ...init, signal });
  }

  async testConnection(apiBase: string) {
    const response = await this.callFetch(endpoint(apiBase, '/health'));
    if (!response.ok) throw new ExtensionApiError(await errorMessage(response), response.status);
  }

  async login(apiBase: string, username: string, password: string, device: ExtensionDevice) {
    const response = await this.callFetch(endpoint(apiBase, '/extension/auth/login'), {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ username, password, device }),
    });
    if (!response.ok) throw new ExtensionApiError(await errorMessage(response), response.status);
    const auth = await readJson<AuthResponse>(response);
    const session: ExtensionSession = { apiBase, accessToken: auth.access_token, refreshToken: auth.refresh_token, device, user: auth.user };
    await this.store.set(session);
    return session;
  }

  async logout() {
    const session = await this.store.get();
    try {
      if (session) {
        await this.callFetch(endpoint(session.apiBase, '/extension/auth/logout'), {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ refresh_token: session.refreshToken }),
        });
      }
    } finally {
      await this.store.clear();
    }
  }

  async collect(url: string) {
    const response = await this.request<{ job: CollectJob }>('/extension/collect', {
      method: 'POST',
      body: JSON.stringify({ url }),
    });
    return response.job;
  }

  private async request<T>(path: string, init: RequestInit = {}, retry = true): Promise<T> {
    const session = await this.store.get();
    if (!session) throw new ExtensionAuthError();

    const response = await this.callFetch(endpoint(session.apiBase, path), {
      ...init,
      headers: {
        'Authorization': `Bearer ${session.accessToken}`,
        'Content-Type': 'application/json',
        ...init.headers,
      },
    });

    if (response.status === 401 && retry) {
      const refreshed = await this.refreshWithLock(session);
      if (!refreshed) {
        await this.store.clear();
        throw new ExtensionAuthError();
      }
      return this.request(path, init, false);
    }
    if (response.status === 401) {
      await this.store.clear();
      throw new ExtensionAuthError();
    }
    if (!response.ok) throw new ExtensionApiError(await errorMessage(response), response.status);
    return readJson<T>(response);
  }

  /**
   * 共用一把按 apiBase 划分的刷新锁：同一时刻只发一次 refresh。
   */
  private refreshWithLock(session: ExtensionSession): Promise<ExtensionSession | null> {
    const existing = inFlightRefresh.get(session.apiBase);
    if (existing) return existing;

    const promise = this.refresh(session).finally(() => {
      inFlightRefresh.delete(session.apiBase);
    });
    inFlightRefresh.set(session.apiBase, promise);
    return promise;
  }

  private async refresh(session: ExtensionSession): Promise<ExtensionSession | null> {
    // 刷新前重新读取最新会话：并发场景下别的请求可能已经完成轮转，
    // 此时直接复用新 token，绝不再拿旧 refresh_token 去换。
    const latest = (await this.store.get()) ?? session;
    if (latest.accessToken && latest.accessToken !== session.accessToken) {
      return latest;
    }

    const response = await this.callFetch(endpoint(latest.apiBase, '/extension/auth/refresh'), {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ refresh_token: latest.refreshToken, device: latest.device }),
    });
    if (!response.ok) return null;

    const auth = await readJson<AuthResponse>(response);
    const next: ExtensionSession = {
      ...latest,
      accessToken: auth.access_token,
      refreshToken: auth.refresh_token,
      user: auth.user,
    };
    await this.store.set(next);
    return next;
  }
}

async function readJson<T>(response: Response): Promise<T> {
  const text = await response.text();
  if (!text) return null as T;
  try {
    return JSON.parse(text) as T;
  } catch {
    throw new ExtensionApiError('服务器返回了无法解析的响应', response.status);
  }
}
