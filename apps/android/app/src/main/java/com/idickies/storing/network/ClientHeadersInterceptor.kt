package com.idickies.storing.network

import com.idickies.storing.ApiConfiguration
import com.idickies.storing.auth.DeviceIdentitySource
import okhttp3.Interceptor
import okhttp3.Response

class ClientHeadersInterceptor(
  private val deviceIdentityProvider: DeviceIdentitySource,
  private val apiBaseUrl: String = ApiConfiguration.baseUrl,
) : Interceptor {
  override fun intercept(chain: Interceptor.Chain): Response {
    val request = chain.request()
    // 只向官方 API 主机注入 Storing 设备头，外部更新镜像/GitHub 一律不加。
    if (!shouldAttachStoringCredentials(request.url, apiBaseUrl)) {
      return chain.proceed(request)
    }
    val identity = deviceIdentityProvider.current()
    return chain.proceed(
      request.newBuilder()
        .header("X-Storing-Client", "android")
        .header("X-Storing-App-Version", identity.appVersion)
        .header("X-Storing-Device-Id", identity.deviceId)
        .build(),
    )
  }
}


class AccessTokenInterceptor(
  private val sessionStore: com.idickies.storing.auth.SessionStore,
  private val apiBaseUrl: String = ApiConfiguration.baseUrl,
) : Interceptor {
  override fun intercept(chain: Interceptor.Chain): Response {
    val request = chain.request()
    if (request.header("Authorization") != null) return chain.proceed(request)
    // 只向官方 API 主机注入 Bearer Token，避免泄漏给更新下载等外部域名。
    if (!shouldAttachStoringCredentials(request.url, apiBaseUrl)) return chain.proceed(request)
    val accessToken = sessionStore.read()?.takeIf { it.hasUsableAccessToken() }?.accessToken
      ?: return chain.proceed(request)
    return chain.proceed(request.newBuilder().header("Authorization", "Bearer $accessToken").build())
  }
}
