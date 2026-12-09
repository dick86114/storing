package com.idickies.storing.ui.components

import com.idickies.storing.R
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.OpenInNew
import androidx.compose.material.icons.outlined.Archive
import androidx.compose.material.icons.outlined.AutoAwesome
import androidx.compose.material.icons.outlined.Star
import androidx.compose.material.icons.outlined.StarBorder
import androidx.compose.material.icons.outlined.IosShare
import androidx.compose.material.icons.outlined.MoveToInbox
import androidx.compose.material.icons.outlined.WarningAmber
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.vectorResource
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

/** Reader actions deliberately use the same floating dock geometry as the library bottom navigation. */
data class ReaderActionBarMetrics(val actionHeight: Dp)

val readerActionBarMetrics = ReaderActionBarMetrics(
  actionHeight = compactBottomBarMetrics.actionHeight,
)

/**
 * One-handed reader dock: 原文 / ✦ 解析 / 收藏 / 归档 / 分享，五等分悬浮胶囊。
 */
@Composable
fun ReaderActionBar(
  source: String?,
  originalUrl: String?,
  isFavorited: Boolean,
  isArchived: Boolean,
  deepAnalysisStatus: String? = null,
  analysisActive: Boolean = false,
  shareEnabled: Boolean,
  onDeepAnalysis: () -> Unit = {},
  onOpenOriginal: () -> Unit,
  onFavorite: () -> Unit,
  onArchive: () -> Unit,
  onShare: () -> Unit,
  modifier: Modifier = Modifier,
) {
  // 微信导入等内部内容使用 qiankunjie:// 标识，不能当作网页原文打开。
  val originalEnabled = originalUrl?.let { it.startsWith("http://") || it.startsWith("https://") } == true
  val deepAnalysisGenerating = deepAnalysisStatus == "queued" || deepAnalysisStatus == "running"
  val deepAnalysisFailed = deepAnalysisStatus == "failed"
  val deepAnalysisIcon = when {
    deepAnalysisGenerating -> ImageVector.vectorResource(R.drawable.ic_sparkles_rectangle_stack)
    deepAnalysisFailed -> Icons.Outlined.WarningAmber
    else -> Icons.Outlined.AutoAwesome
  }
  val deepAnalysisLabel = when {
    deepAnalysisGenerating -> "生成中"
    deepAnalysisFailed -> "解析失败"
    else -> "✦ 解析"
  }
  QiankunjieCompactBottomBar(modifier = modifier) {
    CompactBottomBarItem(
      label = "原文",
      icon = Icons.AutoMirrored.Outlined.OpenInNew,
      selected = false,
      enabled = originalEnabled,
      modifier = androidx.compose.ui.Modifier.weight(1f),
      onClick = onOpenOriginal,
    )
    CompactBottomBarItem(
      label = deepAnalysisLabel,
      icon = deepAnalysisIcon,
      selected = analysisActive && deepAnalysisStatus == "succeeded",
      refreshing = deepAnalysisGenerating,
      modifier = androidx.compose.ui.Modifier.weight(1f),
      onClick = onDeepAnalysis,
    )
    CompactBottomBarItem(
      label = if (isFavorited) "已收藏" else "收藏",
      icon = if (isFavorited) Icons.Outlined.Star else Icons.Outlined.StarBorder,
      selected = isFavorited,
      modifier = androidx.compose.ui.Modifier.weight(1f),
      onClick = onFavorite,
    )
    CompactBottomBarItem(
      label = if (isArchived) "已归档" else "归档",
      icon = if (isArchived) Icons.Outlined.MoveToInbox else Icons.Outlined.Archive,
      selected = isArchived,
      modifier = androidx.compose.ui.Modifier.weight(1f),
      onClick = onArchive,
    )
    CompactBottomBarItem(
      label = "分享",
      icon = Icons.Outlined.IosShare,
      selected = false,
      enabled = shareEnabled,
      modifier = androidx.compose.ui.Modifier.weight(1f),
      onClick = onShare,
    )
  }
}
