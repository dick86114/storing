package com.idickies.storing.uilab

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.outlined.Inbox
import androidx.compose.material.icons.outlined.Inventory2
import androidx.compose.material.icons.outlined.Public
import androidx.compose.material.icons.outlined.StarBorder
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.foundation.layout.size
import com.idickies.storing.library.ArticleCard
import com.idickies.storing.library.BulkToolbarAction
import com.idickies.storing.library.DeleteProgressPolicy
import com.idickies.storing.library.LibraryView
import com.idickies.storing.ui.AppUpdateDialog
import com.idickies.storing.ui.DeleteProgressBar
import com.idickies.storing.ui.ExternalJumpDialog
import com.idickies.storing.ui.ExternalJumpSource
import com.idickies.storing.ui.PendingExternalJump
import com.idickies.storing.ui.components.AndroidBulkActionBar
import com.idickies.storing.ui.components.CompactBottomBarItem
import com.idickies.storing.ui.components.QiankunjieCompactBottomBar
import com.idickies.storing.ui.theme.QiankunjieTheme
import com.idickies.storing.update.AndroidRelease

/** v3.6.2 新增交互的固定夹具，用于 UI Lab 截图验收。 */
@Composable
internal fun UiLabV362Showcase(scenario: UiLabScenario) {
  val palette = QiankunjieTheme.palette
  Box(modifier = Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.statusBars)) {
  when (scenario) {
    UiLabScenario.R5Update -> Box(modifier = Modifier.fillMaxSize().background(palette.listBackground)) {
      Text(
        "资料库（背景）",
        color = palette.inkMuted,
        modifier = Modifier.align(Alignment.TopCenter).padding(top = 80.dp),
      )
      AppUpdateDialog(
        release = r5Release,
        currentVersionName = "0.7.0",
        mandatory = false,
        downloading = false,
        updateStage = null,
        downloadProgress = null,
        installationStarted = false,
        error = null,
        onDismiss = {},
        onDownload = {},
        onIgnore = {},
      )
    }
    UiLabScenario.R5BulkTop, UiLabScenario.R5BulkScrolled -> {
      val scrolled = scenario == UiLabScenario.R5BulkScrolled
      val listState = rememberLazyListState(initialFirstVisibleItemIndex = if (scrolled) 7 else 0)
      val rows = (0 until 8).flatMap { round ->
        UiLabFixtures.library.mapIndexed { index, article -> article.copy(id = round * 100 + index + 1) }
      }
      Column(modifier = Modifier.fillMaxSize().background(palette.listBackground)) {
        Surface(color = palette.canvasBackground) {
          Column {
            Row(
              modifier = Modifier.fillMaxWidth().height(46.dp).padding(horizontal = 14.dp),
              verticalAlignment = Alignment.CenterVertically,
            ) { Text(if (scrolled) "收件箱 · 下滑一屏后长按" else "收件箱 · 顶部第 1 篇长按", color = palette.inkPrimary, fontSize = 13.sp) }
            HorizontalDivider(color = palette.hairline, thickness = 0.8.dp)
          }
        }
        AndroidBulkActionBar(
          view = LibraryView.Inbox,
          isSelecting = true,
          menuExpanded = false,
          selectedIds = UiLabFixtures.library.take(3).map { it.id }.toSet(),
          selectedArticles = UiLabFixtures.library.take(3),
          runningAction = null,
          result = null,
          exportJob = null,
          downloadingExport = false,
          onEnter = {},
          onExit = {},
          onMenuExpandedChange = {},
          onToggle = {},
          onSelectAll = {},
          onInvert = {},
          onAction = { _: BulkToolbarAction, _: Set<Int> -> },
          onDismissResult = {},
          onDownloadExport = {},
          onDismissExportJob = {},
        )
        LazyColumn(state = listState, modifier = Modifier.weight(1f)) {
          itemsIndexed(rows) { index, article -> UiLabBulkRow(article, index) }
        }
      }
    }
    UiLabScenario.R5Favorite -> Column(
      modifier = Modifier.fillMaxSize().background(palette.listBackground).padding(14.dp),
      verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
      Text("未收藏态：星标空心、文案「收藏」", color = palette.inkSecondary, fontSize = 12.sp)
      R5BottomBar(favorited = false)
      Text("已收藏态：星标实心金色、文案「已收藏」", color = palette.inkSecondary, fontSize = 12.sp)
      R5BottomBar(favorited = true)
      Surface(
        color = palette.accentSoftPill,
        contentColor = palette.accentText,
        shape = RoundedCornerShape(10.dp),
        modifier = Modifier.fillMaxWidth(),
      ) {
        Text("已收藏", modifier = Modifier.padding(horizontal = 12.dp, vertical = 9.dp), fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
      }
      Surface(
        color = palette.subtleFill,
        contentColor = palette.inkSecondary,
        shape = RoundedCornerShape(10.dp),
        modifier = Modifier.fillMaxWidth(),
      ) {
        Text("已取消收藏", modifier = Modifier.padding(horizontal = 12.dp, vertical = 9.dp), fontSize = 12.sp, fontWeight = FontWeight.Medium)
      }
      Surface(
        color = androidx.compose.material3.MaterialTheme.colorScheme.error.copy(alpha = 0.10f),
        contentColor = androidx.compose.material3.MaterialTheme.colorScheme.error,
        shape = RoundedCornerShape(10.dp),
        modifier = Modifier.fillMaxWidth(),
      ) {
        Text(
          "收藏失败：网络异常或登录态失效（已回滚）",
          modifier = Modifier.padding(horizontal = 12.dp, vertical = 9.dp),
          fontSize = 12.sp,
          fontWeight = FontWeight.Medium,
        )
      }
      Text("断网 / 离线：离线状态下暂无法同步收藏", color = palette.inkMuted, fontSize = 11.sp)
    }
    UiLabScenario.R5DeleteProgress -> Column(
      modifier = Modifier.fillMaxSize().background(palette.listBackground).padding(14.dp),
      verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
      Text("删除异步进度（普通删除 · 进行中）", color = palette.inkSecondary, fontSize = 12.sp)
      DeleteProgressBar(
        progress = DeleteProgressPolicy.advance(DeleteProgressPolicy.start(setOf(1, 2, 3, 4, 5), isPermanent = false), 2),
      )
      Text("批量永久删除（完成态）", color = palette.inkSecondary, fontSize = 12.sp)
      DeleteProgressBar(
        progress = DeleteProgressPolicy.finish(DeleteProgressPolicy.start(setOf(8, 9, 10), isPermanent = true), deletedCount = 3),
      )
    }
    UiLabScenario.R5BottomBar -> Column(
      modifier = Modifier.fillMaxSize().background(palette.listBackground).padding(14.dp),
      verticalArrangement = Arrangement.spacedBy(20.dp),
    ) {
      Text("展开态：54dp · 图标 + 文字", color = palette.inkSecondary, fontSize = 12.sp)
      R5BottomBar(favorited = false)
      Text("收小态：40dp · 隐字留图标 · 外边距内收", color = palette.inkSecondary, fontSize = 12.sp)
      QiankunjieCompactBottomBar(collapsed = true) {
        R5BottomBarItems(favorited = false)
      }
    }
    UiLabScenario.R5ExternalJump -> Box(modifier = Modifier.fillMaxSize().background(palette.listBackground)) {
      ExternalJumpDialog(
        pending = PendingExternalJump(
          url = "https://mp.weixin.qq.com/s/example-article-link-with-long-query?from=timeline&isappinstalled=1",
          source = ExternalJumpSource.InlineLink,
        ),
        onDismiss = {},
        onOpen = {},
      )
    }
    else -> Unit
  }
  }
}

@Composable
private fun R5BottomBar(favorited: Boolean) {
  QiankunjieCompactBottomBar {
    R5BottomBarItems(favorited = favorited)
  }
}

@Composable
private fun androidx.compose.foundation.layout.RowScope.R5BottomBarItems(favorited: Boolean) {
  R5Item("收件箱", Icons.Outlined.Inbox, selected = false, modifier = Modifier.weight(1f))
  R5Item(if (favorited) "已收藏" else "收藏", if (favorited) Icons.Filled.Star else Icons.Outlined.StarBorder, selected = favorited, modifier = Modifier.weight(1f), haptic = true)
  R5Item("归档", Icons.Outlined.Inventory2, selected = false, modifier = Modifier.weight(1f))
  R5Item("已发布", Icons.Outlined.Public, selected = false, modifier = Modifier.weight(1f))
}

@Composable
private fun R5Item(
  label: String,
  icon: ImageVector,
  selected: Boolean,
  modifier: Modifier,
  haptic: Boolean = false,
) {
  CompactBottomBarItem(
    label = label,
    icon = icon,
    selected = selected,
    hapticFeedback = haptic,
    modifier = modifier,
    onClick = {},
  )
}

@Composable
private fun UiLabBulkRow(article: ArticleCard, index: Int) {
  val palette = QiankunjieTheme.palette
  Row(
    modifier = Modifier
      .fillMaxWidth()
      .background(palette.canvasBackground)
      .padding(horizontal = 14.dp, vertical = 12.dp),
    horizontalArrangement = Arrangement.spacedBy(10.dp),
    verticalAlignment = Alignment.CenterVertically,
  ) {
    Box(modifier = Modifier.size(10.dp).background(palette.accentGold, RoundedCornerShape(5.dp)))
    Text("#${index + 1}", color = palette.inkMuted, fontSize = 11.sp)
    Text(article.displayTitle, color = palette.inkPrimary, fontSize = 13.sp, maxLines = 2)
  }
  HorizontalDivider(color = palette.hairline, thickness = 0.6.dp)
}

private val r5Release = AndroidRelease(
  versionCode = 9,
  versionName = "0.8.0",
  minimumSupportedVersionCode = 1,
  mandatory = false,
  releaseNotes = listOf(
    "## v3.6.2",
    "- 收藏改为乐观更新：点击瞬间翻转，失败自动回滚并提示原因",
    "- 批量操作栏吸顶到导航栏下方，任意滚动位置都不会被遮挡",
    "- 返回键先退出批量操作，不再误触二次返回退出",
    "- 未生成深度报告时不再显示删除入口",
    "- 更新弹窗改为三段式：日志独立滚动，下载按钮常驻",
    "## 体验优化",
    "- 冷启动自动检测一次更新",
    "- 滑动切换 Tab 时底栏选中态零延迟跟手",
    "- 删除与批量删除新增异步进度动画",
    "- 跳转外链前弹出确认，展示完整域名",
    "- 下滑自动收小底栏，回顶或文末丝滑展开",
    "- 长日志滚动到底部仍可一键下载更新",
    "## 稳定性",
    "- 修复弱网下收藏点击无反馈的问题",
    "- 修复批量栏在任意滚动位置被导航栏遮挡的问题",
    "- 修复未生成深度报告仍显示删除入口的问题",
    "- 外链跳转增加域名确认，避免误触离开应用",
    "- 更新检测不再被跨天冷却拦截",
    "- 阅读位置恢复期间锁定底栏展开状态",
    "- 列表与正文底部预留始终按展开态计算，杜绝跳动",
  ),
  apkUrl = "https://example.com/app.apk",
  sha256 = "0".repeat(64),
  publishedAt = "2026-12-09",
)
