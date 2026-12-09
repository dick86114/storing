package com.idickies.storing.update

/**
 * 更新检测的启动策略。
 *
 * v3.6.2 起取消「24 小时跨天冷却」：用户每次冷启动进程都应自动检测一次更新。
 * 同一次进程内通过 [resolveLaunchCheck] 去重，避免 Compose 重组、登录状态变化或
 * 页面切换重复发起检测；手动检测（[force] = true）永远放行。
 */
object UpdateCheckPolicy {
  data class LaunchCheckDecision(
    val shouldRequest: Boolean,
    val markConsumed: Boolean,
  )

  /** 冷启动进程内是否已检测过；由 ViewModel 持有，进程结束即重置。 */
  fun resolveLaunchCheck(hasCheckedOnLaunch: Boolean, force: Boolean): LaunchCheckDecision {
    if (force) return LaunchCheckDecision(shouldRequest = true, markConsumed = hasCheckedOnLaunch)
    if (hasCheckedOnLaunch) return LaunchCheckDecision(shouldRequest = false, markConsumed = true)
    return LaunchCheckDecision(shouldRequest = true, markConsumed = true)
  }

  /**
   * 只有真正拿到服务端响应后才写入检测时间戳；弱网 / 超时 / 非 2xx 一律保留旧值，
   * 保证失败不会「阻塞」下一次冷启动检测，也便于诊断。
   */
  fun nextLastCheck(previousEpochMs: Long, requestSucceeded: Boolean, nowEpochMs: Long): Long =
    if (requestSucceeded) nowEpochMs else previousEpochMs

  /** 非强制更新且用户曾主动忽略过同一版本时，启动检测静默跳过。 */
  fun isIgnoredRelease(ignoredVersionCode: Int, releaseVersionCode: Int, canIgnore: Boolean): Boolean =
    canIgnore && ignoredVersionCode != 0 && ignoredVersionCode == releaseVersionCode
}
