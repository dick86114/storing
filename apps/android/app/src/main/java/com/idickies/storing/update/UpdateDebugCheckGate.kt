package com.idickies.storing.update

/**
 * Debug 构建专用：默认关闭自动更新检测，避免日常开发误触发布源。
 *
 * 只有 [com.idickies.storing.BuildConfig.DEBUG] 为 true 时该开关才被读取
 * （见 [UpdateRepository.check]），因此 Release 构建的检测路径与行为完全不受影响。
 * UI Lab / 本地验证可通过 [enabled] 打开真实的冷启动检测链路。
 */
object UpdateDebugCheckGate {
  @Volatile
  var enabled: Boolean = false
}
