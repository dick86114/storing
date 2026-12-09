package com.idickies.storing.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.outlined.Archive
import androidx.compose.material.icons.outlined.AutoAwesome
import androidx.compose.material.icons.outlined.Category
import androidx.compose.material.icons.outlined.DeleteForever
import androidx.compose.material.icons.outlined.DeleteOutline
import androidx.compose.material.icons.outlined.FolderOpen
import androidx.compose.material.icons.outlined.MoveToInbox
import androidx.compose.material.icons.outlined.Public
import androidx.compose.material.icons.outlined.PublicOff
import androidx.compose.material.icons.outlined.StarBorder
import androidx.compose.material.icons.outlined.TaskAlt
import androidx.compose.material.icons.outlined.UploadFile
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.idickies.storing.library.ArticleBulkExportStatus
import com.idickies.storing.library.BulkToolbarAction
import com.idickies.storing.library.LibraryView
import com.idickies.storing.library.NativeBulkResult
import com.idickies.storing.library.bulkActionConfirmation
import com.idickies.storing.library.bulkToolbarActionTitle
import com.idickies.storing.library.bulkToolbarActions
import com.idickies.storing.ui.QiankunjieAlertDialog
import com.idickies.storing.ui.theme.QiankunjieTheme

/** 批量 ZIP 导出弹窗的三种形态；进行中不可关闭，完成 / 失败必须可关闭。 */
internal enum class BulkExportDialogMode { Progress, Succeeded, Failed }

internal fun bulkExportDialogMode(status: ArticleBulkExportStatus): BulkExportDialogMode = when (status) {
  ArticleBulkExportStatus.Succeeded -> BulkExportDialogMode.Succeeded
  ArticleBulkExportStatus.Failed -> BulkExportDialogMode.Failed
  else -> BulkExportDialogMode.Progress
}

/** 完成与失败弹窗都允许系统返回键 / 点击外部关闭，避免用户被困死。 */
internal fun isBulkExportDialogDismissible(mode: BulkExportDialogMode): Boolean =
  mode != BulkExportDialogMode.Progress

@Composable
fun AndroidBulkActionBar(
  view: LibraryView,
  isSelecting: Boolean,
  menuExpanded: Boolean,
  selectedIds: Set<Int>,
  selectedArticles: List<com.idickies.storing.library.ArticleCard>,
  runningAction: BulkToolbarAction?,
  result: NativeBulkResult?,
  exportJob: com.idickies.storing.library.ArticleBulkExportJob?,
  downloadingExport: Boolean,
  onEnter: () -> Unit,
  onExit: () -> Unit,
  onMenuExpandedChange: (Boolean) -> Unit,
  onToggle: (Int) -> Unit,
  onSelectAll: () -> Unit,
  onInvert: () -> Unit,
  onAction: (BulkToolbarAction, Set<Int>) -> Unit,
  onDismissResult: () -> Unit,
  onDownloadExport: () -> Unit,
  onDismissExportJob: () -> Unit,
  modifier: Modifier = Modifier,
) {
  val palette = QiankunjieTheme.palette
  var pendingAction by remember { mutableStateOf<BulkToolbarAction?>(null) }
  var menuAnchorWidth by remember { mutableStateOf(96.dp) }
  val density = LocalDensity.current

  if (!isSelecting) {
    // 与右侧 LibraryToolChip 同款 32dp 轻边框胶囊，左缘回弹至 14dp 对齐线。
    Row(
      modifier = modifier
        .height(32.dp)
        .clip(RoundedCornerShape(7.dp))
        .background(palette.elevatedSurface)
        .border(1.dp, palette.hairline, RoundedCornerShape(7.dp))
        .clickable(onClick = onEnter)
        .padding(horizontal = 9.dp),
      horizontalArrangement = Arrangement.spacedBy(5.dp),
      verticalAlignment = Alignment.CenterVertically,
    ) {
      androidx.compose.material3.Icon(
        Icons.Outlined.TaskAlt,
        contentDescription = null,
        tint = palette.inkSecondary,
        modifier = Modifier.height(14.dp),
      )
      Text("批量操作", fontSize = 11.sp, color = palette.inkSecondary)
    }
    return
  }

  Surface(
    color = palette.canvasBackground,
    contentColor = palette.inkPrimary,
    modifier = modifier.fillMaxWidth(),
  ) {
    Column {
      Row(
        modifier = Modifier
          .fillMaxWidth()
          .height(46.dp)
          .padding(horizontal = 14.dp),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically,
      ) {
        Surface(
          color = palette.accentSoftPill,
          contentColor = palette.accentText,
          shape = RoundedCornerShape(8.dp),
          border = androidx.compose.foundation.BorderStroke(1.dp, palette.accentBorder),
        ) {
          Text(
            "已选 ${selectedIds.size}",
            fontSize = 11.5.sp,
            fontWeight = androidx.compose.ui.text.font.FontWeight.SemiBold,
            modifier = Modifier.padding(horizontal = 8.dp, vertical = 4.dp),
          )
        }
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
          BulkPill(
            label = "全选",
            enabled = runningAction == null,
            onClick = onSelectAll,
          )
          BulkPill(
            label = "反选",
            enabled = runningAction == null,
            onClick = onInvert,
          )
        }
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
          Box(modifier = Modifier.onGloballyPositioned { coords ->
            menuAnchorWidth = with(density) { coords.size.width.toDp() }
          }) {
            BulkPill(
              label = "批量操作 ▾",
              primary = true,
              enabled = selectedIds.isNotEmpty() && runningAction == null,
              onClick = { onMenuExpandedChange(true) },
            )
            QiankunjieOverflowMenu(
              expanded = menuExpanded,
              onDismissRequest = { onMenuExpandedChange(false) },
              anchorWidth = menuAnchorWidth,
              menuWidth = 216.dp,
            ) {
              QiankunjieMenuSectionLabel("批量动作")
              bulkToolbarActions(view, selectedArticles).forEach { action ->
                QiankunjieMenuItem(
                  text = bulkToolbarActionTitle(action),
                  icon = bulkToolbarActionIcon(action),
                  onClick = {
                    onMenuExpandedChange(false)
                    pendingAction = action
                  },
                )
              }
            }
          }
          BulkPill(
            label = "退出",
            outlined = true,
            enabled = runningAction == null,
            onClick = onExit,
          )
        }
      }
      androidx.compose.material3.HorizontalDivider(color = palette.hairline, thickness = 0.8.dp)
    }
  }

  pendingAction?.let { action ->
    val copy = bulkActionConfirmation(action, selectedIds.size)
    QiankunjieAlertDialog(
      onDismissRequest = { pendingAction = null },
      title = { Text(copy.title) },
      text = { Text(copy.message) },
      dismissButton = {
        TextButton(onClick = { pendingAction = null }) { Text("取消") }
      },
      confirmButton = {
        Button(
          onClick = {
            pendingAction = null
            onAction(action, selectedIds)
          },
          enabled = runningAction == null,
          colors = if (copy.isDanger) {
            ButtonDefaults.buttonColors(
              containerColor = MaterialTheme.colorScheme.error,
              contentColor = MaterialTheme.colorScheme.onError,
            )
          } else {
            ButtonDefaults.buttonColors()
          },
        ) { Text("确认执行") }
      },
    )
  }

  result?.let { result ->
    QiankunjieAlertDialog(
      onDismissRequest = onDismissResult,
      title = { Text("批量结果") },
      text = {
        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
          Text("成功 ${result.succeededCount}，跳过 ${result.skippedCount}，失败 ${result.issues.size}。")
          if (result.issues.isNotEmpty()) {
            LazyColumn(modifier = Modifier.fillMaxWidth().padding(top = 4.dp)) {
              items(result.issues) { issue ->
                Text("#${issue.articleId} · ${issue.code}${issue.message?.let { " · $it" } ?: ""}", style = MaterialTheme.typography.bodySmall)
              }
            }
          }
          result.publications.forEach { publication ->
            Text("文章 #${publication.articleId}：${publication.publicUrl}", style = MaterialTheme.typography.bodySmall)
          }
        }
      },
      confirmButton = {
        TextButton(onClick = onDismissResult) { Text("知道了") }
      },
    )
  }

  exportJob?.let { job ->
    when (bulkExportDialogMode(job.status)) {
      BulkExportDialogMode.Progress -> QiankunjieAlertDialog(
        onDismissRequest = {},
        title = { Text("正在导出 ZIP") },
        text = { Text("已提交 ${job.requestedCount} 篇文章，请稍候。") },
        confirmButton = {},
      )
      BulkExportDialogMode.Succeeded -> QiankunjieAlertDialog(
        onDismissRequest = onDismissExportJob,
        title = { Text("导出完成") },
        text = { Text("成功 ${job.succeededCount} 篇，失败 ${job.failedCount} 篇。") },
        confirmButton = {
          Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            TextButton(onClick = onDownloadExport, enabled = !downloadingExport) {
              Text(if (downloadingExport) "正在下载…" else "下载 ZIP")
            }
            TextButton(onClick = onDismissExportJob) { Text("关闭") }
          }
        },
      )
      BulkExportDialogMode.Failed -> QiankunjieAlertDialog(
        onDismissRequest = onDismissExportJob,
        title = { Text("导出失败") },
        text = { Text("请重新提交批量导出。") },
        confirmButton = { TextButton(onClick = onDismissExportJob) { Text("知道了") } },
      )
    }
  }
}

@Composable
private fun BulkPill(
  label: String,
  enabled: Boolean = true,
  primary: Boolean = false,
  outlined: Boolean = false,
  onClick: () -> Unit,
) {
  val palette = QiankunjieTheme.palette
  val container = when {
    !enabled -> palette.subtleFill
    primary -> palette.accentGold
    else -> palette.subtleFill
  }
  val content = when {
    !enabled -> palette.inkMuted.copy(alpha = 0.5f)
    primary -> palette.onAccentGold
    else -> palette.inkSecondary
  }
  Surface(
    color = container,
    contentColor = content,
    shape = RoundedCornerShape(8.dp),
    border = if (outlined) androidx.compose.foundation.BorderStroke(1.dp, palette.hairline) else null,
    modifier = Modifier
      .height(30.dp)
      .clickable(enabled = enabled, onClick = onClick),
  ) {
    Box(
      modifier = Modifier.padding(horizontal = 10.dp),
      contentAlignment = Alignment.Center,
    ) {
      Text(
        label,
        fontSize = 11.5.sp,
        fontWeight = if (primary) androidx.compose.ui.text.font.FontWeight.SemiBold else androidx.compose.ui.text.font.FontWeight.Medium,
        maxLines = 1,
      )
    }
  }
}

private fun bulkToolbarActionIcon(action: BulkToolbarAction) = when (action) {  BulkToolbarAction.Favorite -> Icons.Outlined.StarBorder
  BulkToolbarAction.Unfavorite -> Icons.Filled.Star
  BulkToolbarAction.Archive -> Icons.Outlined.Archive
  BulkToolbarAction.Unarchive -> Icons.Outlined.MoveToInbox
  BulkToolbarAction.Delete -> Icons.Outlined.DeleteOutline
  BulkToolbarAction.PermanentDelete -> Icons.Outlined.DeleteForever
  BulkToolbarAction.Publish -> Icons.Outlined.Public
  BulkToolbarAction.Unpublish -> Icons.Outlined.PublicOff
  BulkToolbarAction.SetCategory -> Icons.Outlined.Category
  BulkToolbarAction.ReclassifyCategory -> Icons.Outlined.FolderOpen
  BulkToolbarAction.GenerateAi -> Icons.Outlined.AutoAwesome
  BulkToolbarAction.ExportZip -> Icons.Outlined.UploadFile
}
