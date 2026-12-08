package com.idickies.storing.ui.components

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import com.idickies.storing.ui.theme.QiankunjieTheme

/**
 * 全仓统一紧凑开关：约 42 × 24 dp，深色主题下开启轨道与滑块一眼可辨。
 * 不使用系统默认笨重尺寸，也避免出现“切换前后肉眼无差异”的装饰开关。
 */
@Composable
fun QiankunjieSwitch(
  checked: Boolean,
  onCheckedChange: ((Boolean) -> Unit)?,
  modifier: Modifier = Modifier,
  enabled: Boolean = true,
) {
  val palette = QiankunjieTheme.palette
  Box(
    modifier = modifier.size(width = 38.dp, height = 22.dp),
    contentAlignment = Alignment.Center,
  ) {
    Switch(
      checked = checked,
      onCheckedChange = onCheckedChange,
      enabled = enabled,
      modifier = Modifier.scale(0.72f),
      colors = SwitchDefaults.colors(
        checkedThumbColor = Color.White,
        checkedTrackColor = palette.accentFill,
        checkedBorderColor = palette.accentBorder,
        uncheckedThumbColor = palette.inkMuted,
        uncheckedTrackColor = palette.subtleFill,
        uncheckedBorderColor = palette.hairlineStrong,
        disabledCheckedTrackColor = palette.accentFill.copy(alpha = 0.38f),
        disabledUncheckedTrackColor = palette.subtleFill.copy(alpha = 0.55f),
      ),
    )
  }
}
