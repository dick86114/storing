package com.idickies.storing.network

import okhttp3.HttpUrl
import okhttp3.HttpUrl.Companion.toHttpUrlOrNull

/**
 * Storing 账号凭证（Authorization / X-Storing-Device-Id / X-Storing-App-Version）
 * 只允许发往当前 [apiBaseUrl] 对应的、经 HTTPS 加密的官方主机。
 *
 * 更新检查会请求 GitHub Release 与第三方镜像，这些域名绝不能携带
 * Storing Bearer Token 或设备 ID，否则会形成凭证外泄。
 */
internal fun shouldAttachStoringCredentials(url: HttpUrl, apiBaseUrl: String): Boolean {
  if (!url.isHttps) return false
  val apiHost = apiBaseUrl.toHttpUrlOrNull()?.host?.takeIf { it.isNotBlank() } ?: return false
  return url.host.equals(apiHost, ignoreCase = true)
}
