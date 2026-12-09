package com.idickies.storing.network

import okhttp3.Interceptor
import okhttp3.logging.HttpLoggingInterceptor

/** Debug 构建才挂载网络日志；同时脱敏所有凭证相关头。 */
object NetworkLogging {
  fun interceptor(): Interceptor? = HttpLoggingInterceptor().apply {
    level = HttpLoggingInterceptor.Level.BASIC
    redactHeader("X-GitHub-Token")
    redactHeader("Authorization")
    redactHeader("X-Storing-Device-Id")
  }
}
