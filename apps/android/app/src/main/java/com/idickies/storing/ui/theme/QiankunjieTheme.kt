package com.idickies.storing.ui.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Shapes
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/* 乾坤戒「秘境手札」双主题 —— 单一 Token 源，禁止页面写死旧色值。 */

private const val TABULAR_NUMBERS = "tnum"

private val QiankunjieTypography = Typography(
  headlineMedium = TextStyle(
    fontSize = 22.sp,
    lineHeight = 29.sp,
    fontWeight = FontWeight.Bold,
    fontFeatureSettings = TABULAR_NUMBERS,
  ),
  headlineSmall = TextStyle(
    fontSize = 18.sp,
    lineHeight = 25.sp,
    fontWeight = FontWeight.SemiBold,
    fontFeatureSettings = TABULAR_NUMBERS,
  ),
  titleLarge = TextStyle(
    fontSize = 17.sp,
    lineHeight = 24.sp,
    fontWeight = FontWeight.SemiBold,
    fontFeatureSettings = TABULAR_NUMBERS,
  ),
  titleMedium = TextStyle(
    fontSize = 15.sp,
    lineHeight = 21.sp,
    fontWeight = FontWeight.SemiBold,
    fontFeatureSettings = TABULAR_NUMBERS,
  ),
  titleSmall = TextStyle(
    fontSize = 14.sp,
    lineHeight = 20.sp,
    fontWeight = FontWeight.SemiBold,
    fontFeatureSettings = TABULAR_NUMBERS,
  ),
  bodyLarge = TextStyle(fontSize = 15.5.sp, lineHeight = 27.sp, fontFeatureSettings = TABULAR_NUMBERS),
  bodyMedium = TextStyle(fontSize = 14.sp, lineHeight = 21.sp, fontFeatureSettings = TABULAR_NUMBERS),
  bodySmall = TextStyle(fontSize = 12.5.sp, lineHeight = 18.sp, fontFeatureSettings = TABULAR_NUMBERS),
  labelLarge = TextStyle(fontSize = 13.sp, lineHeight = 18.sp, fontWeight = FontWeight.SemiBold, fontFeatureSettings = TABULAR_NUMBERS),
  labelMedium = TextStyle(fontSize = 11.5.sp, lineHeight = 16.sp, fontWeight = FontWeight.Medium, fontFeatureSettings = TABULAR_NUMBERS),
  labelSmall = TextStyle(fontSize = 11.sp, lineHeight = 15.sp, fontWeight = FontWeight.Medium, fontFeatureSettings = TABULAR_NUMBERS),
)

/** 圆角三档强收敛：控件 8、卡片 12、浮层 22。 */
object QiankunjieRadius {
  val Control = 8.dp
  val Card = 12.dp
  val Sheet = 22.dp
}

private val QiankunjieShapes = Shapes(
  extraSmall = RoundedCornerShape(QiankunjieRadius.Control),
  small = RoundedCornerShape(QiankunjieRadius.Control),
  medium = RoundedCornerShape(QiankunjieRadius.Card),
  large = RoundedCornerShape(QiankunjieRadius.Card),
  extraLarge = RoundedCornerShape(QiankunjieRadius.Sheet),
)

private fun QiankunjiePalette.toColorScheme(isDark: Boolean) = if (isDark) {
  darkColorScheme(
    primary = accentFill,
    onPrimary = onAccentGold,
    primaryContainer = accentSoftPill,
    onPrimaryContainer = accentText,
    secondary = accentJade,
    onSecondary = onAccentJade,
    secondaryContainer = accentSoftPill,
    onSecondaryContainer = accentJade,
    tertiary = accentJade,
    tertiaryContainer = accentSoftPill,
    onTertiaryContainer = accentJade,
    error = semanticError,
    onError = if (isDark) Color(0xFF2A0A0F) else Color.White,
    errorContainer = semanticError.copy(alpha = 0.16f),
    onErrorContainer = errorText,
    background = canvasBackground,
    onBackground = inkPrimary,
    surface = elevatedSurface,
    onSurface = inkPrimary,
    surfaceVariant = listBackground,
    onSurfaceVariant = inkSecondary,
    surfaceContainer = elevatedSurface,
    surfaceContainerHigh = elevatedSurface,
    surfaceContainerHighest = canvasBackground,
    surfaceContainerLow = listBackground,
    surfaceContainerLowest = canvasBackground,
    outline = hairlineStrong,
    outlineVariant = hairline,
    surfaceTint = accentGold,
    inverseSurface = inkPrimary,
    inverseOnSurface = canvasBackground,
    inversePrimary = accentGoldDeep,
  )
} else {
  lightColorScheme(
    primary = accentFill,
    onPrimary = onAccentGold,
    primaryContainer = accentSoftPill,
    onPrimaryContainer = accentText,
    secondary = accentJade,
    onSecondary = onAccentJade,
    secondaryContainer = accentSoftPill,
    onSecondaryContainer = accentJade,
    tertiary = accentJade,
    tertiaryContainer = accentSoftPill,
    onTertiaryContainer = accentJade,
    error = semanticError,
    onError = Color.White,
    errorContainer = semanticError.copy(alpha = 0.10f),
    onErrorContainer = errorText,
    background = canvasBackground,
    onBackground = inkPrimary,
    surface = elevatedSurface,
    onSurface = inkPrimary,
    surfaceVariant = listBackground,
    onSurfaceVariant = inkSecondary,
    surfaceContainer = elevatedSurface,
    surfaceContainerHigh = elevatedSurface,
    surfaceContainerHighest = listBackground,
    surfaceContainerLow = listBackground,
    surfaceContainerLowest = canvasBackground,
    outline = hairlineStrong,
    outlineVariant = hairline,
    surfaceTint = accentGold,
    inverseSurface = inkPrimary,
    inverseOnSurface = canvasBackground,
    inversePrimary = accentGold,
  )
}

internal fun isQiankunjieDarkBackground(background: Color): Boolean = background.luminance() < 0.5f

internal fun systemBarsUseDarkIcons(appDarkTheme: Boolean): Boolean = !appDarkTheme

@Composable
fun isQiankunjieDarkTheme(): Boolean = LocalQiankunjiePalette.current.isDark

/**
 * 乾坤戒主题入口。同时以对象形式提供 `QiankunjieTheme.palette` 便捷读取。
 * 换肤只通过 CompositionLocal 响应式刷新，绝不在 NavHost / Scaffold 外层套 key。
 */
object QiankunjieTheme {
  val palette: QiankunjiePalette
    @Composable get() = LocalQiankunjiePalette.current

  @Composable
  operator fun invoke(
    themeStyle: AppThemeStyle = AppThemeStyle.ClassicJade,
    darkTheme: Boolean = isSystemInDarkTheme(),
    uiScale: UiScalePreset = UiScalePreset.Standard,
    content: @Composable () -> Unit,
  ) {
    val palette = resolveQiankunjiePalette(themeStyle, darkTheme)
    val density = LocalDensity.current
    val scaledDensity = Density(
      density = density.density,
      fontScale = density.fontScale * uiScale.scale,
    )
    CompositionLocalProvider(
      LocalQiankunjiePalette provides palette,
      LocalDensity provides scaledDensity,
    ) {
      MaterialTheme(
        colorScheme = palette.toColorScheme(darkTheme),
        typography = QiankunjieTypography,
        shapes = QiankunjieShapes,
        content = content,
      )
    }
  }
}
