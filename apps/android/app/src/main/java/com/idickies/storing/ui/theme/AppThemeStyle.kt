package com.idickies.storing.ui.theme

/** 乾坤戒双主题：黛青墨玉（默认经典升级）与星曜鎏金（全新可选主题）。 */
enum class AppThemeStyle(
  val displayName: String,
  val subtitle: String,
) {
  ClassicJade("黛青墨玉", "默认经典升级 · 松墨青黛 / 澄光玉笺"),
  ObsidianGold("星曜鎏金", "全新可选主题 · 星曜玄黑 / 冷银画廊");

  companion object {
    fun fromName(raw: String?): AppThemeStyle =
      entries.firstOrNull { it.name == raw } ?: ClassicJade
  }
}

/** 界面字号标尺：紧凑 0.92× / 标准 1.00× / 舒展 1.10×。 */
enum class UiScalePreset(
  val label: String,
  val scale: Float,
) {
  Compact("紧凑", 0.92f),
  Standard("标准", 1.00f),
  Large("舒展", 1.10f);

  companion object {
    fun fromName(raw: String?): UiScalePreset =
      entries.firstOrNull { it.name == raw } ?: Standard
  }
}
