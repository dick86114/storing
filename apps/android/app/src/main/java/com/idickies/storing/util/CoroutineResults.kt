package com.idickies.storing.util

import kotlinx.coroutines.CancellationException

/**
 * 与 [runCatching] 类似，但绝不吞掉 [CancellationException]：
 * 协程取消必须继续向上传播，否则会被误当成业务失败写进错误提示或触发 Result.retry()。
 */
inline fun <T> cancellationSafeRunCatching(block: () -> T): Result<T> =
  try {
    Result.success(block())
  } catch (e: CancellationException) {
    throw e
  } catch (e: Throwable) {
    Result.failure(e)
  }

/** 挂起版本，供 suspend 上下文使用。 */
suspend inline fun <T> cancellationSafeSuspendRunCatching(crossinline block: suspend () -> T): Result<T> =
  try {
    Result.success(block())
  } catch (e: CancellationException) {
    throw e
  } catch (e: Throwable) {
    Result.failure(e)
  }
