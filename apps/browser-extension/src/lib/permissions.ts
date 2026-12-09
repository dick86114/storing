export function hostPermissionFor(apiBase: string) {
  const url = new URL(apiBase);
  return `${url.protocol}//${url.host}/*`;
}

function containsPermission(origin: string) {
  return new Promise<boolean>((resolve, reject) => {
    chrome.permissions.contains({ origins: [origin] }, (contains) => {
      const error = chrome.runtime.lastError;
      if (error) {
        reject(new Error(error.message));
        return;
      }
      resolve(Boolean(contains));
    });
  });
}

function requestPermission(origin: string) {
  return new Promise<boolean>((resolve, reject) => {
    chrome.permissions.request({ origins: [origin] }, (granted) => {
      const error = chrome.runtime.lastError;
      if (error) {
        reject(new Error(error.message));
        return;
      }
      resolve(Boolean(granted));
    });
  });
}

/**
 * 首次授权必须真正等待用户在系统弹窗里点击“允许”。
 * 旧实现用 80ms 定时器提前 resolve，弹窗刚出现就被中断，导致首次配置永久失败。
 * 现在：已授权直接返回；未授权时正常等待 chrome.permissions.request 的回调。
 */
export async function requestServerPermission(apiBase: string) {
  const origin = hostPermissionFor(apiBase);
  if (await containsPermission(origin)) return true;
  return requestPermission(origin);
}

export async function removeServerPermission(apiBase: string) {
  return chrome.permissions.remove({ origins: [hostPermissionFor(apiBase)] });
}
