package com.idickies.storing.ui.components

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.OpenInNew
import androidx.compose.material.icons.outlined.Archive
import androidx.compose.material.icons.outlined.Star
import androidx.compose.material.icons.outlined.StarBorder
import androidx.compose.material.icons.outlined.IosShare
import androidx.compose.material.icons.outlined.MoveToInbox
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

/** Reader actions deliberately use the same floating dock geometry as the library bottom navigation. */
data class ReaderActionBarMetrics(val actionHeight: Dp)

val readerActionBarMetrics = ReaderActionBarMetrics(
  actionHeight = compactBottomBarMetrics.actionHeight,
)

/**
 * One-handed reader dock: 原文 / 收藏 / 归档 / 分享，四等分悬浮胶囊。
 *
 * 深度解析的入口与「生成中 / 解析失败」状态统一由顶栏 [ReaderModeSwitch] 的
 * 「✦ 解析」chip 承载，底栏不再重复放置解析动作。
 */
@Composable
fun ReaderActionBar(
  originalUrl: String?,
  isFavorited: Boolean,
  isArchived: Boolean,
  shareEnabled: Boolean,
  onOpenOriginal: () -> Unit,
  onFavorite: () -> Unit,
  onArchive: () -> Unit,
  onShare: () -> Unit,
  modifier: Modifier = Modifier,
  collapsed: Boolean = false,
) {
  // 微信导入等内部内容使用 qiankunjie:// 标识，不能当作网页原文打开。
  val originalEnabled = originalUrl?.let { it.startsWith("http://") || it.startsWith("https://") } == true
  QiankunjieCompactBottomBar(modifier = modifier, collapsed = collapsed) {
    CompactBottomBarItem(
      label = "原文",
      icon = Icons.AutoMirrored.Outlined.OpenInNew,
      selected = false,
      enabled = originalEnabled,
      modifier = Modifier.weight(1f),
      onClick = onOpenOriginal,
    )
    CompactBottomBarItem(
      label = if (isFavorited) "已收藏" else "收藏",
      icon = if (isFavorited) Icons.Outlined.Star else Icons.Outlined.StarBorder,
      selected = isFavorited,
      hapticFeedback = true,
      modifier = Modifier.weight(1f),
      onClick = onFavorite,
    )
    CompactBottomBarItem(
      label = if (isArchived) "已归档" else "归档",
      icon = if (isArchived) Icons.Outlined.MoveToInbox else Icons.Outlined.Archive,
      selected = isArchived,
      modifier = Modifier.weight(1f),
      onClick = onArchive,
    )
    CompactBottomBarItem(
      label = "分享",
      icon = Icons.Outlined.IosShare,
      selected = false,
      enabled = shareEnabled,
      modifier = Modifier.weight(1f),
      onClick = onShare,
    )
  }
}
