package com.idickies.storing.ui.components

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.spring
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import com.idickies.storing.ui.theme.QiankunjieTheme

internal data class QiankunjieSwitchMetrics(
  val width: androidx.compose.ui.unit.Dp,
  val height: androidx.compose.ui.unit.Dp,
  val thumbSize: androidx.compose.ui.unit.Dp,
  val inset: androidx.compose.ui.unit.Dp,
)

internal val qiankunjieSwitchMetrics = QiankunjieSwitchMetrics(
  width = 38.dp,
  height = 22.dp,
  thumbSize = 16.dp,
  inset = 3.dp,
)

/**
 * V1 自绘紧凑开关：38 × 22 dp 胶囊轨道 + 16 dp 纯白滑块。
 * 不使用 Material Switch 的缩放伪装，确保深浅色与两套主题下都精确一致。
 */
@Composable
fun QiankunjieSwitch(
  checked: Boolean,
  onCheckedChange: ((Boolean) -> Unit)?,
  modifier: Modifier = Modifier,
  enabled: Boolean = true,
) {
  val palette = QiankunjieTheme.palette
  val thumbOffset by animateDpAsState(
    targetValue = if (checked) 19.dp else qiankunjieSwitchMetrics.inset,
    animationSpec = spring(dampingRatio = 0.72f, stiffness = 620f),
    label = "switchThumb",
  )
  val trackColor by animateColorAsState(
    targetValue = if (checked) palette.accentGold else palette.subtleFill,
    animationSpec = spring(stiffness = 500f),
    label = "switchTrack",
  )
  val borderColor = if (checked) palette.accentBorder else palette.hairlineStrong
  val contentAlpha = if (enabled) 1f else 0.45f
  Box(
    modifier = modifier
      .size(width = qiankunjieSwitchMetrics.width, height = qiankunjieSwitchMetrics.height)
      .clip(RoundedCornerShape(11.dp))
      .background(trackColor)
      .border(1.dp, borderColor, RoundedCornerShape(11.dp))
      .clickable(
        interactionSource = remember { MutableInteractionSource() },
        indication = null,
        enabled = enabled && onCheckedChange != null,
        role = Role.Switch,
      ) { onCheckedChange?.invoke(!checked) },
    contentAlignment = Alignment.CenterStart,
  ) {
    Box(
      modifier = Modifier
        .padding(horizontal = qiankunjieSwitchMetrics.inset)
        .offset(x = thumbOffset - qiankunjieSwitchMetrics.inset)
        .size(qiankunjieSwitchMetrics.thumbSize)
        .shadow(1.dp, CircleShape, clip = false, ambientColor = Color.Black.copy(alpha = 0.18f))
        .clip(CircleShape)
        .background(Color.White.copy(alpha = contentAlpha)),
    )
  }
}
