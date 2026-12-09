package com.idickies.storing.ui.components

import com.idickies.storing.ui.theme.QiankunjieTheme
import com.idickies.storing.ui.theme.isQiankunjieDarkTheme

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

/**
 * V1 克制清晰版分层：
 * - Chrome：底部悬浮导航 / 阅读底栏，0.88–0.92 半透 + 顶部 1.dp 微亮边；
 * - Panel：普通信息卡片保持 0.94–1.0 高清晰可读底，只留发丝描边；
 * - Control / Accent：控件与主操作，克制高亮。
 */
enum class LiquidGlassRole { Panel, Chrome, Control, Accent }

internal fun liquidGlassBorderColor(
  palette: com.idickies.storing.ui.theme.QiankunjiePalette,
  role: LiquidGlassRole,
): Color = when (role) {
  LiquidGlassRole.Chrome -> palette.hairlineStrong
  LiquidGlassRole.Accent -> palette.accentBorder
  LiquidGlassRole.Control -> palette.hairlineStrong
  LiquidGlassRole.Panel -> palette.hairline
}

data class LiquidGlassTokens(
  val surfaceAlpha: Float,
  val borderAlpha: Float,
  val highlightAlpha: Float,
  val shadowAlpha: Float,
  val shadowElevation: Dp,
)

/**
 * 悬浮底栏在玻璃层内部再垫一层同色 scrim：正文/卡片允许滚到胶囊后方，
 * 仅靠半透明玻璃仍会隐约透出字形，叠加 scrim 后标签区域获得稳定对比。
 * 与 [LiquidGlassRole.Chrome] 的不透明度叠加后，浅色约 0.985、深色约 0.977。
 */
const val liquidGlassChromeScrimAlpha = 0.62f

fun liquidGlassTokens(
  isDark: Boolean,
  role: LiquidGlassRole = LiquidGlassRole.Panel,
): LiquidGlassTokens = when (role) {
  LiquidGlassRole.Panel -> if (isDark) {
    LiquidGlassTokens(0.96f, 0.55f, 0.08f, 0.18f, 0.dp)
  } else {
    LiquidGlassTokens(0.96f, 0.52f, 0.55f, 0.10f, 0.dp)
  }
  LiquidGlassRole.Chrome -> if (isDark) {
    // 悬浮底栏下方允许正文/卡片滚过，深色正文对比更强，需更高不透明度压住叠字。
    LiquidGlassTokens(0.94f, 0.62f, 0.10f, 0.24f, 16.dp)
  } else {
    // 浅色同理：0.96 仍保留克制的半透明质感，但标签不会与下方正文互相干扰。
    LiquidGlassTokens(0.96f, 0.68f, 0.72f, 0.14f, 16.dp)
  }
  LiquidGlassRole.Control -> if (isDark) {
    LiquidGlassTokens(0.90f, 0.58f, 0.10f, 0.10f, 2.dp)
  } else {
    LiquidGlassTokens(0.88f, 0.62f, 0.55f, 0.08f, 2.dp)
  }
  LiquidGlassRole.Accent -> if (isDark) {
    LiquidGlassTokens(0.96f, 0.66f, 0.12f, 0.22f, 12.dp)
  } else {
    LiquidGlassTokens(0.96f, 0.70f, 0.60f, 0.18f, 12.dp)
  }
}

@Composable
fun liquidGlassSurfaceColor(role: LiquidGlassRole = LiquidGlassRole.Chrome): Color {
  val palette = QiankunjieTheme.palette
  val tokens = liquidGlassTokens(palette.isDark, role)
  return if (role == LiquidGlassRole.Chrome) {
    palette.chromeBar
  } else {
    palette.elevatedSurface.copy(alpha = tokens.surfaceAlpha)
  }
}

/** 主画布保持素净：不再铺设大面积炫光渐变。 */
@Composable
fun liquidGlassBackdropBrush(): Brush {
  val palette = QiankunjieTheme.palette
  return SolidColor(palette.canvasBackground)
}

/**
 * 用半透明分层、发丝亮边和柔和投影模拟材质；不引入昂贵的实时全屏模糊。
 */
@Composable
fun Modifier.liquidGlass(
  shape: Shape,
  role: LiquidGlassRole = LiquidGlassRole.Panel,
  tint: Color = Color.Unspecified,
  shadowElevation: Dp? = null,
): Modifier {
  val palette = QiankunjieTheme.palette
  val tokens = liquidGlassTokens(palette.isDark, role)
  val base = when {
    tint != Color.Unspecified -> tint
    role == LiquidGlassRole.Chrome -> palette.chromeBar
    else -> palette.elevatedSurface
  }
  val topAlpha = (tokens.surfaceAlpha + 0.03f).coerceAtMost(1f)
  val bottomAlpha = (tokens.surfaceAlpha - 0.03f).coerceAtLeast(0f)
  // 透明度 Token 已自带 alpha，禁止再用固定 alpha 覆写。
  val borderColor = liquidGlassBorderColor(palette, role)
  val shadowColor = if (palette.isDark) Color.Black else Color(0xFF1C1917)

  val elevation = shadowElevation ?: tokens.shadowElevation
  val decorated = if (elevation > 0.dp) {
    this.shadow(
      elevation = elevation,
      shape = shape,
      clip = false,
      ambientColor = shadowColor.copy(alpha = tokens.shadowAlpha * 0.55f),
      spotColor = shadowColor.copy(alpha = tokens.shadowAlpha),
    )
  } else {
    this
  }

  return decorated
    .clip(shape)
    .background(
      brush = Brush.verticalGradient(
        colors = listOf(
          base.copy(alpha = topAlpha),
          base.copy(alpha = tokens.surfaceAlpha),
          base.copy(alpha = bottomAlpha),
        ),
      ),
      shape = shape,
    )
    .drawWithContent {
      drawContent()
      if (tokens.highlightAlpha > 0f) {
        val y = 0.75.dp.toPx()
        drawLine(
          color = Color.White.copy(alpha = tokens.highlightAlpha),
          start = Offset(size.width * 0.14f, y),
          end = Offset(size.width * 0.86f, y),
          strokeWidth = 1.dp.toPx(),
          cap = StrokeCap.Round,
        )
      }
    }
    .border(BorderStroke(0.8.dp, borderColor), shape)
}

/** 遗留兼容：当前使用轻量材质模拟，不做实时背景模糊。 */
fun Modifier.glassBlurModifier(): Modifier = this

@Composable
fun QiankunjieGlassPanel(
  modifier: Modifier = Modifier,
  shape: Shape = MaterialTheme.shapes.large,
  role: LiquidGlassRole = LiquidGlassRole.Panel,
  tint: Color = Color.Unspecified,
  content: @Composable BoxScope.() -> Unit,
) {
  val palette = QiankunjieTheme.palette
  if (role == LiquidGlassRole.Chrome) {
    Box(modifier = modifier.liquidGlass(shape = shape, role = role, tint = tint)) {
      content()
    }
  } else {
    Surface(
      modifier = modifier,
      shape = shape,
      color = palette.elevatedSurface,
      contentColor = palette.inkPrimary,
      border = BorderStroke(1.dp, palette.hairline),
      tonalElevation = 0.dp,
      shadowElevation = 0.dp,
    ) {
      Box(content = content)
    }
  }
}
