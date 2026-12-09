import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { requestServerPermission } from './permissions';

const apiBase = 'https://storing.example.com/api/v1';
const origin = 'https://storing.example.com/*';

describe('requestServerPermission', () => {
  beforeEach(() => {
    vi.stubGlobal('chrome', {
      runtime: { lastError: undefined },
      permissions: {
        contains: vi.fn(),
        request: vi.fn(),
      },
    });
  });

  afterEach(() => {
    vi.unstubAllGlobals();
  });

  it('已授权时不再触发系统授权弹窗', async () => {
    vi.mocked(chrome.permissions.contains).mockImplementation((_details, callback) => {
      callback(true);
    });

    await expect(requestServerPermission(apiBase)).resolves.toBe(true);
    expect(chrome.permissions.contains).toHaveBeenCalledWith({ origins: [origin] }, expect.any(Function));
    expect(chrome.permissions.request).not.toHaveBeenCalled();
  });

  it('首次授权会等待用户点击允许的回调，而不是提前中止', async () => {
    let resolveRequest: ((granted: boolean) => void) | null = null;
    vi.mocked(chrome.permissions.contains).mockImplementation((_details, callback) => {
      callback(false);
    });
    vi.mocked(chrome.permissions.request).mockImplementation((_details, callback) => {
      resolveRequest = callback;
    });

    const promise = requestServerPermission(apiBase);
    // 给异步 contains 一个 tick，确认 request 已发起但尚未 resolve
    await Promise.resolve();
    expect(chrome.permissions.request).toHaveBeenCalledWith({ origins: [origin] }, expect.any(Function));

    // 用户在弹窗中点击“允许”后才应返回 true
    resolveRequest?.(true);
    await expect(promise).resolves.toBe(true);
  });

  it('用户拒绝授权时返回 false', async () => {
    vi.mocked(chrome.permissions.contains).mockImplementation((_details, callback) => {
      callback(false);
    });
    vi.mocked(chrome.permissions.request).mockImplementation((_details, callback) => {
      callback(false);
    });

    await expect(requestServerPermission(apiBase)).resolves.toBe(false);
  });
});
