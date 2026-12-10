package com.idickies.storing.network

import okhttp3.Interceptor

/** Release 构建不打包日志拦截器，返回 null。 */
object NetworkLogging {
  fun interceptor(): Interceptor? = null
}
