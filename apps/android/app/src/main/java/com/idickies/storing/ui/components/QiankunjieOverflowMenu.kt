package com.idickies.storing.ui.components

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.idickies.storing.ui.theme.QiankunjieTheme

/** Menu geometry shared by every 乾坤戒 overflow menu. */
object QiankunjieMenuTokens {
  val cornerRadius: Dp = 16.dp
  val hairlineWidth: Dp = 0.8.dp
  val itemHeight: Dp = 44.dp
  val iconSize: Dp = 18.dp
  val horizontalPadding: Dp = 14.dp
  val itemFontSize = 14.sp
  val sectionFontSize = 11.sp
  val dividerThickness: Dp = 0.5.dp
  val maxScreenHeightFraction: Float = 0.6f
  val screenEdgeMargin: Dp = 12.dp
}

/**
 * 统一弹层菜单容器。
 *
 * - 以 anchor 右上角为基准右对齐展开（右缘落在 anchor 右缘，距屏幕 12dp 由顶栏留白保证）；
 * - 最大高度为屏高 60%，超出后内部滚动；
 * - 使用卡片同源的 elevatedSurface + 16dp 圆角 + 0.8dp hairline 描边。
 */
@Composable
fun QiankunjieOverflowMenu(
  expanded: Boolean,
  onDismissRequest: () -> Unit,
  anchorWidth: Dp,
  modifier: Modifier = Modifier,
  menuWidth: Dp = 248.dp,
  content: @Composable ColumnScope.() -> Unit,
) {
  val palette = QiankunjieTheme.palette
  val screenHeight = LocalConfiguration.current.screenHeightDp.dp
  val shape = RoundedCornerShape(QiankunjieMenuTokens.cornerRadius)
  DropdownMenu(
    expanded = expanded,
    onDismissRequest = onDismissRequest,
    // DropdownMenu 以 anchor 左上角为原点；把内容右移 (anchorWidth - menuWidth)
    // 后，菜单右缘与 anchor 右缘对齐，避免被窗口夹到屏幕中部。
    offset = DpOffset(anchorWidth - menuWidth, 4.dp),
    scrollState = rememberScrollState(),
    modifier = modifier
      .width(menuWidth)
      .heightIn(max = screenHeight * QiankunjieMenuTokens.maxScreenHeightFraction),
    shape = shape,
    containerColor = palette.elevatedSurface,
    tonalElevation = 0.dp,
    shadowElevation = 10.dp,
    border = BorderStroke(QiankunjieMenuTokens.hairlineWidth, palette.hairline),
    content = content,
  )
}

/** 44dp 标准行高的菜单条目：14sp 正文、18dp 图标。 */
@Composable
fun QiankunjieMenuItem(
  text: String,
  onClick: () -> Unit,
  modifier: Modifier = Modifier,
  icon: ImageVector? = null,
  enabled: Boolean = true,
  danger: Boolean = false,
  tint: Color? = null,
  trailing: (@Composable () -> Unit)? = null,
) {
  val palette = QiankunjieTheme.palette
  val color = when {
    !enabled -> palette.inkMuted.copy(alpha = 0.38f)
    tint != null -> tint
    danger -> palette.errorText
    else -> palette.inkPrimary
  }
  Row(
    modifier = modifier
      .fillMaxWidth()
      .height(QiankunjieMenuTokens.itemHeight)
      .clickable(enabled = enabled, onClick = onClick)
      .padding(horizontal = QiankunjieMenuTokens.horizontalPadding),
    verticalAlignment = Alignment.CenterVertically,
  ) {
    if (icon != null) {
      Icon(
        imageVector = icon,
        contentDescription = null,
        tint = color,
        modifier = Modifier.size(QiankunjieMenuTokens.iconSize),
      )
      Spacer(Modifier.width(11.dp))
    }
    Text(
      text = text,
      fontSize = QiankunjieMenuTokens.itemFontSize,
      color = color,
      maxLines = 1,
      overflow = TextOverflow.Ellipsis,
      modifier = Modifier.weight(1f),
    )
    trailing?.invoke()
  }
}

/** 分组标题：11sp inkMuted。 */
@Composable
fun QiankunjieMenuSectionLabel(text: String) {
  Text(
    text = text,
    fontSize = QiankunjieMenuTokens.sectionFontSize,
    color = QiankunjieTheme.palette.inkMuted,
    modifier = Modifier.padding(
      start = QiankunjieMenuTokens.horizontalPadding,
      end = QiankunjieMenuTokens.horizontalPadding,
      top = 8.dp,
      bottom = 4.dp,
    ),
  )
}

/** 分组分隔线：0.5dp hairline。 */
@Composable
fun QiankunjieMenuDivider() {
  HorizontalDivider(
    modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.dp),
    thickness = QiankunjieMenuTokens.dividerThickness,
    color = QiankunjieTheme.palette.hairline,
  )
}
