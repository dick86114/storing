package com.idickies.storing.ui.theme

import androidx.compose.runtime.Immutable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.ui.graphics.Color
import kotlin.math.pow

/**
 * 「秘境手札 · 纳须弥于一戒」单一语义色板。
 *
 * 全仓只允许从这里读取颜色，禁止在页面里继续写死旧薄荷绿 / 赤陶棕。
 * 两套主题 × 深浅色共 4 套组合，全部由 [resolveQiankunjiePalette] 解析。
 */
@Immutable
data class QiankunjiePalette(
  val style: AppThemeStyle,
  val isDark: Boolean,
  val canvasBackground: Color,
  val listBackground: Color,
  val elevatedSurface: Color,
  val chromeBar: Color,
  val subtleFill: Color,
  val popoverSurface: Color,
  val inkPrimary: Color,
  val inkSecondary: Color,
  val inkMuted: Color,
  val hairline: Color,
  val hairlineStrong: Color,
  val accentGold: Color,
  val accentGoldDeep: Color,
  val onAccentGold: Color,
  val accentSoftPill: Color,
  val accentBorder: Color,
  val aiGlowStart: Color,
  val aiGlowEnd: Color,
  val accentJade: Color,
  val onAccentJade: Color,
  val semanticError: Color,
) {
  /**
   * 用于文字 / 图标的金色。浅色主题下用更深的金阶，保证在素净纸面上
   * 也满足 WCAG AA 4.5:1；深色主题继续使用明亮暖金。
   */
  val accentText: Color get() = if (isDark) accentGold else accentGoldDeep

  /** 主按钮底色：浅色主题使用深金阶，让反白文字仍然清晰。 */
  val accentFill: Color get() = if (isDark) accentGold else accentGoldDeep

  /** 危险 / 失败操作的前景色，浅色主题沿用更深的警示红。 */
  val errorText: Color get() = if (isDark) semanticError else Color(0xFFB91C1C)
}

val LocalQiankunjiePalette = compositionLocalOf {
  resolveQiankunjiePalette(AppThemeStyle.ClassicJade, isDark = false)
}

val ClassicJadeDarkPalette = QiankunjiePalette(
  style = AppThemeStyle.ClassicJade,
  isDark = true,
  canvasBackground = Color(0xFF0B1211),
  listBackground = Color(0xFF0F1716),
  elevatedSurface = Color(0xFF152220),
  chromeBar = Color(0xFF0F1816).copy(alpha = 0.90f),
  subtleFill = Color(0xFFECFDF5).copy(alpha = 0.055f),
  popoverSurface = Color(0xFF121D1B).copy(alpha = 0.96f),
  inkPrimary = Color(0xFFEFECE6),
  inkSecondary = Color(0xFFBFCAC5),
  inkMuted = Color(0xFF849892),
  hairline = Color(0xFFD1FAE5).copy(alpha = 0.085f),
  hairlineStrong = Color(0xFFD1FAE5).copy(alpha = 0.16f),
  accentGold = Color(0xFFE8B558),
  accentGoldDeep = Color(0xFFC98E32),
  onAccentGold = Color(0xFF171206),
  accentSoftPill = Color(0xFFE8B558).copy(alpha = 0.14f),
  accentBorder = Color(0xFFE8B558).copy(alpha = 0.34f),
  aiGlowStart = Color(0xFFE8B558).copy(alpha = 0.13f),
  aiGlowEnd = Color(0xFF4FD1B3).copy(alpha = 0.055f),
  accentJade = Color(0xFF4FD1B3),
  onAccentJade = Color(0xFF06231D),
  semanticError = Color(0xFFFB7185),
)

val ClassicJadeLightPalette = QiankunjiePalette(
  style = AppThemeStyle.ClassicJade,
  isDark = false,
  canvasBackground = Color(0xFFFFFEFC),
  listBackground = Color(0xFFF8F6F1),
  elevatedSurface = Color(0xFFFFFFFF),
  chromeBar = Color(0xFFFFFEFC).copy(alpha = 0.92f),
  subtleFill = Color(0xFF1C1917).copy(alpha = 0.045f),
  popoverSurface = Color(0xFFFFFEFC).copy(alpha = 0.97f),
  inkPrimary = Color(0xFF17191E),
  inkSecondary = Color(0xFF3A3F4A),
  inkMuted = Color(0xFF666B76),
  hairline = Color(0xFF1C1917).copy(alpha = 0.08f),
  hairlineStrong = Color(0xFF1C1917).copy(alpha = 0.14f),
  accentGold = Color(0xFFB86B11),
  accentGoldDeep = Color(0xFF925208),
  onAccentGold = Color(0xFFFFFFFF),
  accentSoftPill = Color(0xFFB86B11).copy(alpha = 0.10f),
  accentBorder = Color(0xFFB86B11).copy(alpha = 0.30f),
  aiGlowStart = Color(0xFFB86B11).copy(alpha = 0.095f),
  aiGlowEnd = Color(0xFFD99B38).copy(alpha = 0.035f),
  accentJade = Color(0xFF0F8A6E),
  onAccentJade = Color(0xFFFFFFFF),
  semanticError = Color(0xFFDC2626),
)

val ObsidianGoldDarkPalette = QiankunjiePalette(
  style = AppThemeStyle.ObsidianGold,
  isDark = true,
  canvasBackground = Color(0xFF0C0F15),
  listBackground = Color(0xFF11141C),
  elevatedSurface = Color(0xFF181D29),
  chromeBar = Color(0xFF11141C).copy(alpha = 0.90f),
  subtleFill = Color(0xFFFFFFFF).copy(alpha = 0.05f),
  popoverSurface = Color(0xFF151923).copy(alpha = 0.96f),
  inkPrimary = Color(0xFFF2F4F8),
  inkSecondary = Color(0xFFBEC7D5),
  inkMuted = Color(0xFF828C9E),
  hairline = Color(0xFFFFFFFF).copy(alpha = 0.08f),
  hairlineStrong = Color(0xFFFFFFFF).copy(alpha = 0.15f),
  accentGold = Color(0xFFF5C469),
  accentGoldDeep = Color(0xFFD99B38),
  onAccentGold = Color(0xFF171207),
  accentSoftPill = Color(0xFFF5C469).copy(alpha = 0.12f),
  accentBorder = Color(0xFFF5C469).copy(alpha = 0.32f),
  aiGlowStart = Color(0xFFF5C469).copy(alpha = 0.12f),
  aiGlowEnd = Color(0xFFD99B38).copy(alpha = 0.05f),
  accentJade = Color(0xFF3EC4A4),
  onAccentJade = Color(0xFF06231D),
  semanticError = Color(0xFFF87171),
)

val ObsidianGoldLightPalette = QiankunjiePalette(
  style = AppThemeStyle.ObsidianGold,
  isDark = false,
  canvasBackground = Color(0xFFFFFFFF),
  listBackground = Color(0xFFF4F6FA),
  elevatedSurface = Color(0xFFFFFFFF),
  chromeBar = Color(0xFFFFFFFF).copy(alpha = 0.92f),
  subtleFill = Color(0xFF0F141F).copy(alpha = 0.042f),
  popoverSurface = Color(0xFFFFFFFF).copy(alpha = 0.97f),
  inkPrimary = Color(0xFF0F141F),
  inkSecondary = Color(0xFF333D4E),
  inkMuted = Color(0xFF5F6B7E),
  hairline = Color(0xFF0F141F).copy(alpha = 0.08f),
  hairlineStrong = Color(0xFF0F141F).copy(alpha = 0.14f),
  accentGold = Color(0xFFC27A10),
  accentGoldDeep = Color(0xFF9A5E08),
  onAccentGold = Color(0xFFFFFFFF),
  accentSoftPill = Color(0xFFC27A10).copy(alpha = 0.095f),
  accentBorder = Color(0xFFC27A10).copy(alpha = 0.32f),
  aiGlowStart = Color(0xFFC27A10).copy(alpha = 0.085f),
  aiGlowEnd = Color(0xFF0D9488).copy(alpha = 0.03f),
  accentJade = Color(0xFF0D9488),
  onAccentJade = Color(0xFFFFFFFF),
  semanticError = Color(0xFFDC2626),
)

fun resolveQiankunjiePalette(style: AppThemeStyle, isDark: Boolean): QiankunjiePalette = when (style) {
  AppThemeStyle.ClassicJade -> if (isDark) ClassicJadeDarkPalette else ClassicJadeLightPalette
  AppThemeStyle.ObsidianGold -> if (isDark) ObsidianGoldDarkPalette else ObsidianGoldLightPalette
}

/** 将带透明度的前景色压在不透明背景上，得到实际渲染色。 */
fun Color.compositeOver(background: Color): Color {
  val foregroundAlpha = alpha.coerceIn(0f, 1f)
  return Color(
    red = red * foregroundAlpha + background.red * (1f - foregroundAlpha),
    green = green * foregroundAlpha + background.green * (1f - foregroundAlpha),
    blue = blue * foregroundAlpha + background.blue * (1f - foregroundAlpha),
    alpha = 1f,
  )
}

/** WCAG 2.x 相对亮度对比度，供主题自测与可访问性回归使用。 */
fun contrastRatio(foreground: Color, background: Color): Float {
  val a = foreground.relativeLuminance()
  val b = background.relativeLuminance()
  val lighter = maxOf(a, b)
  val darker = minOf(a, b)
  return (lighter + 0.05f) / (darker + 0.05f)
}

private fun Color.relativeLuminance(): Float {
  fun channel(value: Float): Float =
    if (value <= 0.04045f) value / 12.92f
    else ((value + 0.055f) / 1.055f).toDouble().pow(2.4).toFloat()
  return 0.2126f * channel(red) + 0.7152f * channel(green) + 0.0722f * channel(blue)
}
