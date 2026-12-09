package com.idickies.storing.ui

import com.idickies.storing.ui.theme.isQiankunjieDarkTheme

import android.content.ClipboardManager
import android.content.Context
import android.Manifest
import android.view.ViewGroup
import android.content.Intent
import android.widget.Toast
import android.net.Uri
import androidx.activity.compose.BackHandler
import androidx.activity.ComponentActivity
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.waitForUpOrCancellation
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.staggeredgrid.LazyVerticalStaggeredGrid
import androidx.compose.foundation.lazy.staggeredgrid.LazyStaggeredGridState
import androidx.compose.foundation.lazy.staggeredgrid.StaggeredGridCells
import androidx.compose.foundation.lazy.staggeredgrid.StaggeredGridItemSpan
import androidx.compose.foundation.lazy.staggeredgrid.rememberLazyStaggeredGridState
import androidx.compose.foundation.lazy.staggeredgrid.items as staggeredItems
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Add
import androidx.compose.material.icons.outlined.AddLink
import androidx.compose.material.icons.outlined.Archive
import androidx.compose.material.icons.outlined.AutoAwesome
import androidx.compose.material.icons.outlined.Brightness4
import androidx.compose.material.icons.outlined.BrightnessAuto
import androidx.compose.material.icons.outlined.DarkMode
import androidx.compose.material.icons.outlined.Info
import androidx.compose.material.icons.outlined.LightMode
import androidx.compose.material.icons.outlined.Check
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material.icons.outlined.Clear
import androidx.compose.material.icons.outlined.Close
import androidx.compose.material.icons.outlined.CloudDownload
import androidx.compose.material.icons.outlined.CloudDone
import androidx.compose.material.icons.outlined.CloudOff
import androidx.compose.material.icons.outlined.ContentPaste
import androidx.compose.material.icons.outlined.DeleteSweep
import androidx.compose.material.icons.outlined.ErrorOutline
import androidx.compose.material.icons.outlined.Edit
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material.icons.automirrored.outlined.OpenInNew
import androidx.compose.material.icons.outlined.DeleteForever
import androidx.compose.material.icons.outlined.DeleteOutline
import androidx.compose.material.icons.outlined.FolderOpen
import androidx.compose.material.icons.outlined.FilterList
import androidx.compose.material.icons.outlined.IosShare
import androidx.compose.material.icons.outlined.Link
import androidx.compose.material.icons.automirrored.outlined.Logout
import androidx.compose.material.icons.outlined.Image
import androidx.compose.material.icons.outlined.Inventory2
import androidx.compose.material.icons.automirrored.outlined.Label
import androidx.compose.material.icons.outlined.Inbox
import androidx.compose.material.icons.outlined.Person
import androidx.compose.material.icons.outlined.Public
import androidx.compose.material.icons.outlined.ViewAgenda
import androidx.compose.material.icons.outlined.ViewModule
import androidx.compose.material.icons.outlined.VerticalAlignTop
import androidx.compose.material.icons.outlined.MoreVert
import androidx.compose.material.icons.outlined.MoveToInbox
import androidx.compose.material.icons.outlined.Replay
import androidx.compose.material.icons.outlined.Sync
import androidx.compose.material.icons.automirrored.outlined.Sort
import androidx.compose.material.icons.outlined.ArrowDownward
import androidx.compose.material.icons.outlined.ArrowUpward
import androidx.compose.material.icons.automirrored.outlined.ViewList
import androidx.compose.material.icons.outlined.Search
import androidx.compose.material.icons.outlined.Settings
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.outlined.StarBorder
import androidx.compose.material.icons.outlined.TaskAlt
import androidx.compose.material3.AssistChip
import androidx.compose.material3.AssistChipDefaults
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Badge
import androidx.compose.material3.BadgedBox
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.SnackbarResult
import androidx.compose.material3.Surface
import com.idickies.storing.library.DeleteProgressState
import androidx.compose.material3.TextButton
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.core.app.ActivityCompat
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.input.nestedscroll.NestedScrollConnection
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.platform.LocalDensity
import com.idickies.storing.ui.components.compactBottomBarMetrics
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.swiperefreshlayout.widget.SwipeRefreshLayout
import androidx.compose.ui.unit.DpOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.viewinterop.AndroidView
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import com.idickies.storing.R
import com.idickies.storing.BuildConfig
import com.idickies.storing.ai.aiStatusText
import com.idickies.storing.collect.CollectJobsViewModel
import com.idickies.storing.collect.ManualCollectUrl
import com.idickies.storing.collect.shouldDismissManualCollectDialog
import com.idickies.storing.collect.ShareCollectViewModel
import com.idickies.storing.ui.components.ActiveCollectJobsCard
import com.idickies.storing.ui.components.ReaderActionBar
import com.idickies.storing.ui.components.CompactBottomBarItem
import com.idickies.storing.ui.components.QiankunjieCompactBottomBar
import com.idickies.storing.ui.components.QiankunjieOverflowMenu
import com.idickies.storing.ui.components.QiankunjieMenuItem
import com.idickies.storing.ui.components.QiankunjieMenuSectionLabel
import com.idickies.storing.ui.components.QiankunjieMenuDivider
import com.idickies.storing.ui.components.LiquidGlassRole
import com.idickies.storing.ui.components.liquidGlass
import com.idickies.storing.ui.components.liquidGlassBackdropBrush
import com.idickies.storing.ui.components.liquidGlassSurfaceColor
import coil3.compose.AsyncImage
import kotlin.math.abs
import kotlin.math.roundToInt
import kotlinx.coroutines.launch
import com.idickies.storing.library.ArticleCard
import com.idickies.storing.categories.CategoryCreationResult
import com.idickies.storing.library.ArticleCategory
import com.idickies.storing.library.CategoryAssignmentResult
import com.idickies.storing.library.ArticleCategoryResult
import com.idickies.storing.library.ArticleDetail
import com.idickies.storing.library.DeepAnalysisReport
import com.idickies.storing.library.DeepAnalysisUiState
import com.idickies.storing.library.CategoryMutationRequest
import com.idickies.storing.library.ArticleListPresentationMode
import com.idickies.storing.library.ArticleProcessingAction
import com.idickies.storing.library.PublicationAction
import com.idickies.storing.library.ArchiveSourceFilter
import com.idickies.storing.network.ArticleCounts
import com.idickies.storing.network.MobileCollectJob
import com.idickies.storing.library.LibraryView
import com.idickies.storing.library.BulkToolbarAction
import com.idickies.storing.library.LibrarySort
import com.idickies.storing.library.librarySortOrderOptions
import com.idickies.storing.library.LibraryViewModel
import com.idickies.storing.library.LibraryLayoutViewModel
import com.idickies.storing.library.LibraryUiState
import com.idickies.storing.library.shouldLoadMore
import com.idickies.storing.library.canManageArticle
import com.idickies.storing.library.publicationAction
import com.idickies.storing.library.remainingCategoryAssignmentIds
import com.idickies.storing.library.archiveSourceFilters
import com.idickies.storing.library.toggleArchiveBatchSelection
import com.idickies.storing.reader.ReaderWebView
import com.idickies.storing.reader.ReaderPreferences
import androidx.compose.material.icons.outlined.WarningAmber
import com.idickies.storing.reader.ReaderPreferencesViewModel
import com.idickies.storing.reader.ReaderColorScheme
import com.idickies.storing.reader.ReaderDocument
import com.idickies.storing.ui.components.QiankunjieArticleCard
import com.idickies.storing.ui.components.QiankunjieGridArticleCard
import com.idickies.storing.ui.components.QiankunjieCompactArticleRow
import com.idickies.storing.ui.components.AndroidBulkActionBar
import com.idickies.storing.ui.theme.AppThemeStyle
import com.idickies.storing.ui.theme.ThemeMode
import com.idickies.storing.ui.theme.UiScalePreset

internal enum class LibraryTabInteraction { Select, ScrollToStart, Refresh }

internal fun libraryTabInteraction(
  active: LibraryView,
  tapped: LibraryView,
  @Suppress("UNUSED_PARAMETER") isDoubleTap: Boolean,
): LibraryTabInteraction = when {
  active != tapped -> LibraryTabInteraction.Select
  else -> LibraryTabInteraction.ScrollToStart
}

internal fun adjacentLibraryView(current: LibraryView, dragDistancePx: Float, thresholdPx: Float = 88f): LibraryView? {
  if (kotlin.math.abs(dragDistancePx) < thresholdPx) return null
  val nextIndex = (LibraryView.entries.indexOf(current) + if (dragDistancePx < 0f) 1 else -1)
    .coerceIn(0, LibraryView.entries.lastIndex)
  return LibraryView.entries[nextIndex].takeUnless { it == current }
}

internal data class LibraryRefreshAnchor(
  val itemIndex: Int,
  val itemOffset: Int,
)

/** Keeps list refresh from unexpectedly jumping the reader back to the top. */
internal fun restoreLibraryRefreshAnchor(anchor: LibraryRefreshAnchor, itemCount: Int): LibraryRefreshAnchor {
  val itemIndex = anchor.itemIndex.coerceIn(0, (itemCount - 1).coerceAtLeast(0))
  return LibraryRefreshAnchor(
    itemIndex = itemIndex,
    itemOffset = if (itemIndex == anchor.itemIndex) anchor.itemOffset else 0,
  )
}

internal enum class LibraryTopAction { Collect, Search, More }

/**
 * 资料库「更多」菜单的四个入口。
 *
 * 列表布局与明暗模式快捷切换已从菜单移除（设置页已提供），菜单只保留
 * 采集任务、设置、检查更新、关于，并以纯函数固定顺序便于单测。
 */
internal enum class LibraryMoreMenuItem { Tasks, Settings, Update, About }

internal data class LibraryMoreMenuRow(
  val item: LibraryMoreMenuItem,
  val showsActiveJobBadge: Boolean,
)

/** 菜单条目集合的纯函数版本，便于单元测试锁定固定的四项顺序。 */
internal fun libraryMoreMenuItems(activeJobCount: Int): List<LibraryMoreMenuRow> = listOf(
  LibraryMoreMenuRow(item = LibraryMoreMenuItem.Tasks, showsActiveJobBadge = activeJobCount > 0),
  LibraryMoreMenuRow(item = LibraryMoreMenuItem.Settings, showsActiveJobBadge = false),
  LibraryMoreMenuRow(item = LibraryMoreMenuItem.Update, showsActiveJobBadge = false),
  LibraryMoreMenuRow(item = LibraryMoreMenuItem.About, showsActiveJobBadge = false),
)

internal fun libraryMoreMenuSectionLabel(item: LibraryMoreMenuItem): String = when (item) {
  LibraryMoreMenuItem.Tasks -> "采集任务"
  LibraryMoreMenuItem.Settings -> "设置"
  LibraryMoreMenuItem.Update -> "检查更新"
  LibraryMoreMenuItem.About -> "关于"
}

internal data class LibraryTopBarPresentation(
  val actions: List<LibraryTopAction>,
  val themeModes: List<ThemeMode>,
)

internal data class LibraryTopSearchPresentation(
  val showsSearchField: Boolean,
)

internal data class LibraryTopBarSubtitle(
  val label: String,
  val recordCount: Int?,
)

/**
 * Keeps the currently selected library view's total visible in the top bar while
 * avoiding a misleading total for cross-view search results.
 */
internal fun libraryTopBarSubtitle(
  view: LibraryView,
  searchQuery: String,
  counts: ArticleCounts?,
  archiveCategory: ArticleCategory? = null,
  archiveCategoryCount: Int? = null,
): LibraryTopBarSubtitle {
  if (searchQuery.isNotBlank()) return LibraryTopBarSubtitle(label = "搜索结果", recordCount = null)
  if (view == LibraryView.Archive && archiveCategory != null) {
    return LibraryTopBarSubtitle(label = archiveCategory.name, recordCount = archiveCategoryCount ?: 0)
  }
  val total = counts?.let {
    when (view) {
      LibraryView.Inbox -> it.inbox
      LibraryView.Favorites -> it.favorites
      LibraryView.Archive -> it.archive
      LibraryView.Published -> it.published
    }
  }?.takeIf { it > 0 }
  return LibraryTopBarSubtitle(label = view.label, recordCount = total)
}

internal val libraryTopBarPresentation = LibraryTopBarPresentation(
  actions = listOf(LibraryTopAction.Collect, LibraryTopAction.Search, LibraryTopAction.More),
  themeModes = listOf(ThemeMode.System, ThemeMode.Dark, ThemeMode.Light),
)

internal fun libraryTopSearchPresentation(searchOpen: Boolean) = LibraryTopSearchPresentation(
  showsSearchField = searchOpen,
)

internal data class LibraryControlMetrics(
  val triggerHeight: androidx.compose.ui.unit.Dp,
  val presentationCellSize: androidx.compose.ui.unit.Dp,
)

internal data class LibraryArchiveControlMetrics(
  val maxRows: Int,
  val toolbarHeight: androidx.compose.ui.unit.Dp,
  val batchActionSharesToolbar: Boolean,
)

internal data class LibraryMenuMetrics(
  val moreMenuWidth: androidx.compose.ui.unit.Dp,
  val sortMenuWidth: androidx.compose.ui.unit.Dp,
  val sourceMenuWidth: androidx.compose.ui.unit.Dp,
)

internal data class LibraryInteractionMetrics(
  val searchFieldHeight: androidx.compose.ui.unit.Dp,
  val searchDebounceMillis: Long,
  val pagerBeyondViewportPageCount: Int,
  val lightCardShadowElevation: androidx.compose.ui.unit.Dp,
)

internal data class ShimmerColors(
  val baseAlpha: Float,
  val highlightAlpha: Float,
  val usesDarkSurfaceBase: Boolean,
)

internal val libraryControlShape = RoundedCornerShape(14.dp)

internal val libraryControlMetrics = LibraryControlMetrics(
  triggerHeight = 40.dp,
  presentationCellSize = 36.dp,
)

internal val libraryArchiveControlMetrics = LibraryArchiveControlMetrics(
  maxRows = 2,
  toolbarHeight = 32.dp,
  batchActionSharesToolbar = true,
)

/** 资料库全页统一左右对齐参考线：顶栏、分类条、归档工具栏、文章行与悬浮底栏共用 14dp。 */
internal val libraryListHorizontalRail = 14.dp

/** 分类芯片条固定高度（不再被 M3 TextButton 的 48dp 最小可点高撑开）。 */
internal val libraryCategoryChipHeight = 28.dp

internal val libraryMenuMetrics = LibraryMenuMetrics(
  moreMenuWidth = 216.dp,
  sortMenuWidth = 216.dp,
  sourceMenuWidth = 280.dp,
)

internal val libraryInteractionMetrics = LibraryInteractionMetrics(
  searchFieldHeight = 42.dp,
  searchDebounceMillis = 180L,
  pagerBeyondViewportPageCount = 0,
  lightCardShadowElevation = 0.dp,
)

internal data class CategoryAssignmentPresentation(
  val supportsQuickCreate: Boolean,
  val usesCategoryColorIndicator: Boolean,
)

internal val categoryAssignmentPresentation = CategoryAssignmentPresentation(
  supportsQuickCreate = true,
  usesCategoryColorIndicator = true,
)

internal fun isLibraryPagerUserScrollEnabled(categoryStripPressed: Boolean): Boolean = !categoryStripPressed

/** 微信导入等内部内容使用 qiankunjie:// 标识，不能当作网页原文打开或分享。 */
private fun isWebOriginalUrl(url: String?): Boolean =
  url?.startsWith("http://") == true || url?.startsWith("https://") == true

private fun Modifier.pauseLibraryPagerWhilePressed(onPressedChanged: (Boolean) -> Unit): Modifier =
  pointerInput(onPressedChanged) {
    awaitEachGesture {
      awaitFirstDown(requireUnconsumed = false)
      onPressedChanged(true)
      try {
        waitForUpOrCancellation()
      } finally {
        onPressedChanged(false)
      }
    }
  }

internal fun shimmerColors(isDark: Boolean): ShimmerColors = if (isDark) {
  ShimmerColors(baseAlpha = 0.14f, highlightAlpha = 0.28f, usesDarkSurfaceBase = true)
} else {
  ShimmerColors(baseAlpha = 0.06f, highlightAlpha = 0.14f, usesDarkSurfaceBase = false)
}

internal fun usesMasonryGrid(mode: ArticleListPresentationMode): Boolean = mode == ArticleListPresentationMode.Grid

internal fun shouldShowLibrarySkeleton(loading: Boolean, articles: List<*>, isColdStart: Boolean): Boolean =
  loading && articles.isEmpty() && isColdStart

@Composable
internal fun LibrarySortMenu(
  expanded: Boolean,
  onDismissRequest: () -> Unit,
  anchorWidth: androidx.compose.ui.unit.Dp,
  view: LibraryView,
  selectedSort: LibrarySort,
  sortOrder: String,
  onSelectSort: (LibrarySort) -> Unit,
  onSelectSortOrder: (String) -> Unit,
  onReset: () -> Unit,
) {
  val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  val defaultSort = LibrarySort.defaultFor(view)
  val isDefault = selectedSort == defaultSort && sortOrder == "desc"
  QiankunjieOverflowMenu(
    expanded = expanded,
    onDismissRequest = onDismissRequest,
    anchorWidth = anchorWidth,
    menuWidth = libraryMenuMetrics.sortMenuWidth,
  ) {
    QiankunjieMenuSectionLabel("排序方式")
    LibrarySort.availableFor(view).forEach { sort ->
      val selected = sort == selectedSort
      QiankunjieMenuItem(
        text = sort.label,
        icon = when (sort) {
          LibrarySort.Collected -> Icons.Outlined.MoveToInbox
          LibrarySort.Favorited -> Icons.Outlined.StarBorder
          LibrarySort.Archived -> Icons.Outlined.Archive
          LibrarySort.Published -> Icons.Outlined.Public
        },
        tint = if (selected) palette.accentText else null,
        onClick = { onSelectSort(sort) },
        trailing = {
          if (selected) {
            Icon(Icons.Outlined.Check, contentDescription = "当前排序方式", tint = palette.accentText, modifier = Modifier.size(18.dp))
          }
        },
      )
    }
    QiankunjieMenuDivider()
    QiankunjieMenuSectionLabel("排序顺序")
    Surface(
      modifier = Modifier.fillMaxWidth().padding(horizontal = 14.dp),
      color = palette.subtleFill,
      shape = RoundedCornerShape(12.dp),
      border = androidx.compose.foundation.BorderStroke(0.8.dp, palette.hairline),
    ) {
      Row(modifier = Modifier.padding(4.dp), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        librarySortOrderOptions.forEach { option ->
          val selected = option.value == sortOrder
          TextButton(
            onClick = { onSelectSortOrder(option.value) },
            modifier = Modifier.weight(1f).height(34.dp),
            contentPadding = PaddingValues(0.dp),
            colors = androidx.compose.material3.ButtonDefaults.textButtonColors(
              containerColor = if (selected) palette.accentGold else Color.Transparent,
              contentColor = if (selected) palette.onAccentGold else palette.inkMuted,
            ),
          ) {
            Icon(
              if (option.value == "desc") Icons.Outlined.ArrowDownward else Icons.Outlined.ArrowUpward,
              contentDescription = option.label,
              modifier = Modifier.size(18.dp),
            )
          }
        }
      }
    }
    QiankunjieMenuDivider()
    TextButton(
      onClick = onReset,
      enabled = !isDefault,
      modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp),
    ) {
      Text("重置默认", fontSize = 13.sp)
    }
  }
}

@Composable
internal fun LibraryMoreMenu(
  expanded: Boolean,
  onDismissRequest: () -> Unit,
  anchorWidth: androidx.compose.ui.unit.Dp,
  activeJobCount: Int,
  onOpenTasks: () -> Unit,
  onOpenSettings: () -> Unit,
  onCheckUpdate: () -> Unit,
  onOpenAbout: () -> Unit,
) {
  val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  QiankunjieOverflowMenu(
    expanded = expanded,
    onDismissRequest = onDismissRequest,
    anchorWidth = anchorWidth,
    menuWidth = libraryMenuMetrics.moreMenuWidth,
  ) {
    libraryMoreMenuItems(activeJobCount).forEach { row ->
      if (row.item == LibraryMoreMenuItem.Update) QiankunjieMenuDivider()
      when (row.item) {
        LibraryMoreMenuItem.Tasks -> QiankunjieMenuItem(
          text = "采集任务",
          icon = Icons.Outlined.TaskAlt,
          onClick = { onDismissRequest(); onOpenTasks() },
          trailing = if (row.showsActiveJobBadge) {
            {
              Surface(color = palette.accentSoftPill, shape = CircleShape) {
                Text(
                  activeJobCount.toString(),
                  fontSize = 11.sp,
                  fontWeight = FontWeight.SemiBold,
                  color = palette.accentText,
                  modifier = Modifier.padding(horizontal = 7.dp, vertical = 2.dp),
                )
              }
            }
          } else {
            null
          },
        )
        LibraryMoreMenuItem.Settings -> QiankunjieMenuItem(
          text = "设置",
          icon = Icons.Outlined.Settings,
          onClick = { onDismissRequest(); onOpenSettings() },
        )
        LibraryMoreMenuItem.Update -> QiankunjieMenuItem(
          text = "检查更新",
          icon = Icons.Outlined.Sync,
          onClick = { onDismissRequest(); onCheckUpdate() },
          trailing = {
            Text(
              "v${BuildConfig.VERSION_NAME}",
              fontSize = 12.sp,
              color = palette.inkMuted,
              maxLines = 1,
            )
          },
        )
        LibraryMoreMenuItem.About -> QiankunjieMenuItem(
          text = "关于",
          icon = Icons.Outlined.Info,
          onClick = { onDismissRequest(); onOpenAbout() },
        )
      }
    }
  }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LibraryScreen(
  username: String?,
  sharedText: String?,
  onSharedTextConsumed: () -> Unit,
  openArticleId: Int?,
  onArticleOpened: () -> Unit,
  openPublicId: String? = null,
  onPublicIdOpened: () -> Unit = {},
  openCollectJobs: Boolean,
  onCollectJobsOpened: () -> Unit,
  openDeepAnalysis: Boolean = false,
  onDeepAnalysisOpened: () -> Unit = {},
  openMcpSettings: Boolean = false,
  onMcpSettingsOpened: () -> Unit = {},
  clipboardCollectUrl: String? = null,
  onClipboardCollectUrlConsumed: () -> Unit = {},
  onManualUpdateCheck: () -> Unit,
  updateChecking: Boolean,
  updateSource: com.idickies.storing.update.UpdateSource = com.idickies.storing.update.UpdateSource.Official,
  onUpdateSourceChange: (com.idickies.storing.update.UpdateSource) -> Unit = {},
  gitHubTokenState: com.idickies.storing.update.GitHubTokenUiState = com.idickies.storing.update.GitHubTokenUiState(),
  onSaveGitHubToken: (String) -> Unit = {},
  onRemoveGitHubToken: () -> Unit = {},
  themeMode: ThemeMode,
  onThemeModeChange: (ThemeMode) -> Unit,
  themeStyle: AppThemeStyle,
  onThemeStyleChange: (AppThemeStyle) -> Unit,
  uiScale: UiScalePreset,
  onUiScaleChange: (UiScalePreset) -> Unit,
  showReaderProgress: Boolean,
  onShowReaderProgressChange: (Boolean) -> Unit,
  isAuthenticated: Boolean,
  isAdmin: Boolean,
  biometricAvailable: Boolean,
  biometricEnabled: Boolean,
  onBiometricEnabledChange: (Boolean) -> Unit,
  floatingCollectEnabled: Boolean = true,
  onFloatingCollectEnabledChange: (Boolean) -> Unit = {},
  readerColorScheme: ReaderColorScheme,
  onRequestLogin: () -> Unit,
  onLogout: () -> Unit,
  openSettingsRequest: Boolean = false,
  onSettingsRequestConsumed: () -> Unit = {},
  libraryViewModel: LibraryViewModel = hiltViewModel(),
  collectViewModel: ShareCollectViewModel = hiltViewModel(),
  jobsViewModel: CollectJobsViewModel = hiltViewModel(),
  readerPreferencesViewModel: ReaderPreferencesViewModel = hiltViewModel(),
  libraryLayoutViewModel: LibraryLayoutViewModel = hiltViewModel(),
  readingJournalViewModel: ReadingJournalViewModel = hiltViewModel(),
) {
  val isDarkAppearance = isQiankunjieDarkTheme()
  val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  val readingJournal by readingJournalViewModel.snapshot.collectAsStateWithLifecycle()
  val state by libraryViewModel.state.collectAsStateWithLifecycle()
  val readerPreferences by readerPreferencesViewModel.preferences.collectAsStateWithLifecycle()
  val collectState by collectViewModel.state.collectAsStateWithLifecycle()
  val jobsState by jobsViewModel.state.collectAsStateWithLifecycle()
  val lifecycleOwner = LocalLifecycleOwner.current
  var showTasks by remember { mutableStateOf(false) }
  var showManualCollect by remember { mutableStateOf(false) }
  var categoryStripPressed by remember { mutableStateOf(false) }
  var manualCollectInitialUrl by rememberSaveable { mutableStateOf("") }
  var manualCollectSessionId by rememberSaveable { mutableStateOf(0) }
  var showReaderSettings by remember { mutableStateOf(false) }
  var showSharePoster by remember { mutableStateOf(false) }
  var showChangePassword by remember { mutableStateOf(false) }
  var showOfflineContent by remember { mutableStateOf(false) }
  var showMcp by remember { mutableStateOf(false) }
  var showAiSettings by remember { mutableStateOf(false) }
  var showAdmin by remember { mutableStateOf(false) }
  var showDeviceSessions by remember { mutableStateOf(false) }
  var showSettings by remember { mutableStateOf(false) }
  var showCategoryManagement by remember { mutableStateOf(false) }
  var showAbout by remember { mutableStateOf(false) }
  var moreExpanded by remember { mutableStateOf(false) }
  var lastOpenedArticleId by rememberSaveable { mutableStateOf<Int?>(null) }
  var showLibrarySearch by rememberSaveable { mutableStateOf(false) }
  // 布局偏好持久化在 SharedPreferences 里，冷启动也能沿用上次选择。
  val presentationMode by libraryLayoutViewModel.presentationMode.collectAsStateWithLifecycle()
  val inboxListState = rememberLazyStaggeredGridState()
  val favoritesListState = rememberLazyStaggeredGridState()
  val archiveListState = rememberLazyStaggeredGridState()
  val publishedListState = rememberLazyStaggeredGridState()
  val settingsListState = rememberLazyListState()
  var expandedSettingsSections by remember { mutableStateOf(emptySet<SettingsSection>()) }
  fun listStateFor(view: LibraryView): LazyStaggeredGridState = when (view) {
    LibraryView.Inbox -> inboxListState
    LibraryView.Favorites -> favoritesListState
    LibraryView.Archive -> archiveListState
    LibraryView.Published -> publishedListState
  }
  val libraryListState = listStateFor(state.view)
  val tabContentStates = remember { mutableStateMapOf<LibraryView, LibraryUiState>() }
  val batchStates = remember { mutableStateMapOf<LibraryView, LibraryBatchState>() }
  LaunchedEffect(state.view) {
    // 切走 Tab 时清空其它页的批量态，避免离屏页残余状态截获返回键。
    batchStates.keys.filter { it != state.view }.forEach { batchStates.remove(it) }
  }
  LaunchedEffect(state) {
    val cached = tabContentStates[state.view]
    val shouldKeepCachedContent = state.loading && state.articles.isEmpty() && !cached?.articles.isNullOrEmpty()
    if (!shouldKeepCachedContent) tabContentStates[state.view] = state
  }
  var longPressedArticle by remember { mutableStateOf<com.idickies.storing.library.ArticleCard?>(null) }
  var pendingPurgeCard by remember { mutableStateOf<com.idickies.storing.library.ArticleCard?>(null) }
  var archiveCategoryTarget by remember { mutableStateOf<ArchiveCategoryTarget?>(null) }
  val scope = androidx.compose.runtime.rememberCoroutineScope()
  val density = LocalDensity.current
  val bottomBarCollapseController = remember(density) { com.idickies.storing.ui.components.BottomBarScrollCollapseController(density.density) }
  var bottomBarCollapsed by remember { mutableStateOf(false) }
  LaunchedEffect(state.view) {
    bottomBarCollapseController.reset()
    bottomBarCollapsed = false
  }
  val snackbarHostState = remember { SnackbarHostState() }
  LaunchedEffect(state.deleteProgress?.finished) {
    if (state.deleteProgress?.finished == true) {
      kotlinx.coroutines.delay(1100)
      libraryViewModel.dismissDeleteProgress()
    }
  }
  val context = LocalContext.current
  LaunchedEffect(state.favoriteMessage) {
    // Toast 在列表与阅读器都可见，避免详情页缺少 Snackbar 宿主导致「点了没反应」。
    state.favoriteMessage?.let { message ->
      Toast.makeText(context, message, Toast.LENGTH_SHORT).show()
      libraryViewModel.clearFavoriteMessage()
    }
  }
  val onCategoryAssigned: (String) -> Unit = { message ->
    Toast.makeText(context, message, Toast.LENGTH_SHORT).show()
  }
  var refreshAnchor by remember { mutableStateOf<LibraryRefreshAnchor?>(null) }
  var refreshWasObserved by remember { mutableStateOf(false) }

  LaunchedEffect(username, isAuthenticated) {
    archiveCategoryTarget = null
    libraryViewModel.closeDetail()
    libraryViewModel.prepareArchiveCategories()
  }
  LaunchedEffect(openSettingsRequest) {
    if (openSettingsRequest) {
      showSettings = true
      onSettingsRequestConsumed()
    }
  }

  fun refreshListPreservingPosition() {
    refreshAnchor = LibraryRefreshAnchor(
      itemIndex = libraryListState.firstVisibleItemIndex,
      itemOffset = libraryListState.firstVisibleItemScrollOffset,
    )
    libraryViewModel.refresh()
  }

  fun openManualCollect(initialUrl: String = "") {
    manualCollectInitialUrl = initialUrl
    manualCollectSessionId += 1
    collectViewModel.clearSubmissionResult()
    showManualCollect = true
  }

  LaunchedEffect(state.refreshing) {
    if (state.refreshing) {
      refreshWasObserved = true
    } else if (refreshWasObserved) {
      val anchor = refreshAnchor
      refreshWasObserved = false
      refreshAnchor = null
      anchor?.let {
        kotlinx.coroutines.yield()
        val restored = restoreLibraryRefreshAnchor(it, libraryListState.layoutInfo.totalItemsCount)
        libraryListState.scrollToItem(restored.itemIndex, restored.itemOffset)
      }
    }
  }
  DisposableEffect(lifecycleOwner) {
    val observer = LifecycleEventObserver { _, event ->
      when (event) {
        Lifecycle.Event.ON_START -> jobsViewModel.start()
        Lifecycle.Event.ON_STOP -> jobsViewModel.stop()
        else -> Unit
      }
    }
    lifecycleOwner.lifecycle.addObserver(observer)
    if (lifecycleOwner.lifecycle.currentState.isAtLeast(Lifecycle.State.STARTED)) jobsViewModel.start()
    onDispose {
      lifecycleOwner.lifecycle.removeObserver(observer)
      jobsViewModel.stop()
    }
  }
  DisposableEffect(Unit) {
    if (android.os.Build.VERSION.SDK_INT >= 33 && context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED) {
      // 通过 ContextWrapper 安全解包 Activity，避免在非 Activity 宿主下强转崩溃。
      val activity = generateSequence(context as Context?) { (it as? android.content.ContextWrapper)?.baseContext }
        .filterIsInstance<androidx.activity.ComponentActivity>()
        .firstOrNull()
      activity?.let {
        ActivityCompat.requestPermissions(it, arrayOf(Manifest.permission.POST_NOTIFICATIONS), 102)
      }
    }
    onDispose { }
  }
  LaunchedEffect(Unit) { collectViewModel.resumePendingSubmissions() }
  LaunchedEffect(Unit) {
    jobsViewModel.completionEvents.collect { job ->
      val title = job.title ?: job.normalizedUrl
      if (snackbarHostState.showSnackbar("已采集《$title》，刷新后可在收件箱查看", "刷新查看") == SnackbarResult.ActionPerformed) {
        libraryViewModel.select(LibraryView.Inbox)
        libraryViewModel.refresh()
      }
    }
  }
  LaunchedEffect(state.offlineError) {
    state.offlineError?.let { message ->
      snackbarHostState.showSnackbar(message)
      libraryViewModel.clearOfflineError()
    }
  }
  LaunchedEffect(sharedText) {
    if (sharedText != null) {
      collectViewModel.receiveSharedText(sharedText)
      onSharedTextConsumed()
    }
  }
  LaunchedEffect(openArticleId) {
    if (openArticleId != null) {
      lastOpenedArticleId = openArticleId
      readingJournalViewModel.recordOpen(openArticleId)
      libraryViewModel.open(openArticleId)
      onArticleOpened()
    }
  }
  LaunchedEffect(openPublicId) {
    if (openPublicId != null) {
      libraryViewModel.openByPublicId(openPublicId)
      onPublicIdOpened()
    }
  }
  LaunchedEffect(openMcpSettings) {
    if (openMcpSettings) {
      showMcp = true
      onMcpSettingsOpened()
    }
  }
  LaunchedEffect(isAuthenticated) {
    if (!isAuthenticated && state.view != LibraryView.Published) {
      libraryViewModel.select(LibraryView.Published)
    }
  }
  LaunchedEffect(openCollectJobs) {
    if (openCollectJobs) {
      showTasks = true
      onCollectJobsOpened()
    }
  }
  // 深度报告通知深链：等目标文章详情加载完成后再自动切到解析页并拉取报告。
  var pendingOpenAnalysis by remember { mutableStateOf(false) }
  LaunchedEffect(openDeepAnalysis, state.detail?.id) {
    if (openDeepAnalysis && state.detail != null) {
      pendingOpenAnalysis = true
      onDeepAnalysisOpened()
    }
  }
  LaunchedEffect(clipboardCollectUrl, isAuthenticated) {
    if (isAuthenticated && clipboardCollectUrl != null) {
      openManualCollect(clipboardCollectUrl)
      onClipboardCollectUrlConsumed()
    }
  }

  BackHandler(enabled = showSettings || showCategoryManagement || showReaderSettings || showSharePoster || showChangePassword || showOfflineContent || showMcp || showAiSettings || showAdmin || showDeviceSessions || showTasks || showManualCollect) {
    when {
      showCategoryManagement -> showCategoryManagement = false
      showReaderSettings -> showReaderSettings = false
      showSharePoster -> showSharePoster = false
      showChangePassword -> showChangePassword = false
      showOfflineContent -> showOfflineContent = false
      showMcp -> showMcp = false
      showAiSettings -> showAiSettings = false
      showAdmin -> showAdmin = false
      showDeviceSessions -> showDeviceSessions = false
      showSettings -> showSettings = false
      showTasks -> showTasks = false
      showManualCollect -> showManualCollect = false
    }
  }

  val detail = state.detail
  val detailError = state.detailError
  val activeBatchState = batchStates[state.view] ?: LibraryBatchState()
  LaunchedEffect(activeBatchState.batchMode) {
    if (activeBatchState.batchMode) {
      bottomBarCollapseController.reset()
      bottomBarCollapsed = false
    }
  }
  BackHandler(
    enabled = detail == null && activeBatchState.batchMode &&
      !showSettings && !showCategoryManagement && !showReaderSettings && !showSharePoster &&
      !showChangePassword && !showOfflineContent && !showMcp && !showAiSettings &&
      !showAdmin && !showDeviceSessions && !showTasks && !showManualCollect,
  ) {
    when (LibraryBackPolicy.resolve(
      batchMode = activeBatchState.batchMode,
      bulkMenuExpanded = activeBatchState.bulkMenuExpanded,
      categoryPickerOpen = activeBatchState.categoryPickerOpen,
      archivePickerOpen = activeBatchState.archivePickerOpen,
    )) {
      LibraryBackAction.CloseBulkMenu -> batchStates[state.view] = activeBatchState.copy(bulkMenuExpanded = false)
      LibraryBackAction.CloseCategoryPicker -> batchStates[state.view] = activeBatchState.copy(categoryPickerOpen = false)
      LibraryBackAction.CloseArchivePicker -> batchStates[state.view] = activeBatchState.copy(archivePickerOpen = false)
      LibraryBackAction.ExitBatchMode -> batchStates[state.view] = LibraryBatchState()
      LibraryBackAction.ExitApplication -> Unit
    }
  }
  // 任何来源加载出的文章详情（含公开阅读 / 离线阅读）都计入今日阅历；记录按天去重。
  LaunchedEffect(detail?.id) {
    detail?.id?.let(readingJournalViewModel::recordOpen)
  }
  when {
    showLibrarySearch -> LibrarySearchScreen(initialQuery = state.searchQuery, state = state, onBack = { libraryViewModel.search(""); showLibrarySearch = false }, onSearch = libraryViewModel::search, onOpen = { id -> lastOpenedArticleId = id; readingJournalViewModel.recordOpen(id); libraryViewModel.open(id) }, onLongPress = { longPressedArticle = it })

    showReaderSettings -> ReaderSettingsScreen(onBack = { showReaderSettings = false })
    showSharePoster && detail != null && detail.publicId != null -> SharePosterScreen(
      article = detail,
      publicUrl = "https://storing.idickies.cc/p/${detail.publicId}",
      onBack = { showSharePoster = false },
    )
    showOfflineContent -> OfflineContentScreen(
      onBack = { showOfflineContent = false },
      onOpenArticle = { articleId ->
        showOfflineContent = false
        libraryViewModel.openOffline(articleId)
      },
    )
    showMcp -> McpScreen(onBack = { showMcp = false })
    showAiSettings -> AiSettingsScreen(onBack = { showAiSettings = false })
    showAdmin -> AdminScreen(onBack = { showAdmin = false })
    showChangePassword -> ChangePasswordScreen(
      onBack = { showChangePassword = false },
      onPasswordChanged = onLogout,
    )
    showDeviceSessions -> DeviceSessionsScreen(onBack = { showDeviceSessions = false })
    showCategoryManagement -> CategoryManagementScreen(
      onBack = {
        showCategoryManagement = false
        libraryViewModel.prepareArchiveCategories()
      },
    )
    showSettings -> QiankunjieSettingsScreen(
      checkingUpdate = updateChecking,
      themeMode = themeMode,
      onThemeModeChange = onThemeModeChange,
      themeStyle = themeStyle,
      onThemeStyleChange = onThemeStyleChange,
      uiScale = uiScale,
      onUiScaleChange = onUiScaleChange,
      showReaderProgress = showReaderProgress,
      onShowReaderProgressChange = onShowReaderProgressChange,
      presentationMode = presentationMode,
      onPresentationModeChange = libraryLayoutViewModel::setPresentationMode,
      readingJournal = readingJournal,
      onCheckUpdate = onManualUpdateCheck,
      updateSource = updateSource,
      onUpdateSourceChange = onUpdateSourceChange,
      gitHubTokenState = gitHubTokenState,
      onSaveGitHubToken = onSaveGitHubToken,
      onRemoveGitHubToken = onRemoveGitHubToken,
      onOpenReaderSettings = { showReaderSettings = true },
      onOpenChangePassword = { showChangePassword = true },
      onOpenOfflineContent = { showOfflineContent = true },
      onOpenMcp = { showMcp = true },
      onOpenAi = { showAiSettings = true },
      onOpenCategoryManagement = { showCategoryManagement = true },
      onOpenAdmin = if (isAdmin) ({ showAdmin = true }) else null,
      biometricAvailable = biometricAvailable,
      biometricEnabled = biometricEnabled,
      onBiometricEnabledChange = onBiometricEnabledChange,
      floatingCollectEnabled = floatingCollectEnabled,
      onFloatingCollectEnabledChange = onFloatingCollectEnabledChange,
      onOpenDeviceSessions = { showDeviceSessions = true },
      onLogout = { showSettings = false; onLogout() },
      onBack = { showSettings = false },
      expandedSettingsSections = expandedSettingsSections,
      onToggleSettingsSection = { section ->
        expandedSettingsSections = if (section in expandedSettingsSections) {
          expandedSettingsSections - section
        } else {
          expandedSettingsSections + section
        }
      },
      listState = settingsListState,
    )
    detail != null -> ArticleReader(
      article = detail,
      sourceViewTitle = state.view.label,
      uiScale = uiScale,
      onBack = libraryViewModel::closeDetail,
      canManage = canManageArticle(isAuthenticated, state.view),
      themeStyle = themeStyle,
      showReaderProgress = showReaderProgress,
      readerColorScheme = readerColorScheme,
      readerPreferences = readerPreferences,
      processingAction = state.processingAction,
      permanentDeleting = state.permanentDeleting,
      detailRefreshing = state.detailRefreshing,
      detailRefreshVersion = state.detailRefreshVersion,
      savedReadingPosition = state.savedReadingPosition,
      isOfflineAvailable = state.isOfflineAvailable,
      isReadingOffline = state.isReadingOffline,
      isReadingCached = state.isReadingCached,
      downloadingOffline = state.downloadingOffline,
      deepAnalysis = state.deepAnalysis,
      startInAnalysisMode = pendingOpenAnalysis,
      onAnalysisStarted = { pendingOpenAnalysis = false },
      onOpenOfflineAsset = libraryViewModel::openOfflineAsset,
      onLoadReaderImage = { url, headers -> libraryViewModel.loadReaderImage(detail.id, url, headers) },
      onReaderPageFinished = { libraryViewModel.refreshReaderAssets(detail.id) },
      onFavorite = { libraryViewModel.toggleFavorite(detail) },
      onArchive = {
        if (detail.isArchived) libraryViewModel.toggleArchive(detail)
        else {
          libraryViewModel.prepareArchiveCategories()
          archiveCategoryTarget = ArchiveCategoryTarget.Detail(detail)
        }
      },
      archiveCategories = state.archiveCategories,
      recentArchiveCategories = state.recentArchiveCategories,
      archiveCategoriesLoading = state.archiveCategoriesLoading,
      archiveCategoriesError = state.archiveCategoriesError,
      onRetryArchiveCategories = libraryViewModel::prepareArchiveCategories,
      onAssignCategory = { category ->
        libraryViewModel.assignCategoryToArticle(detail.id, category, archiveIfNeeded = false)
      },
      onCreateCategory = libraryViewModel::createCategoryForAssignment,
      onCategoryAssigned = onCategoryAssigned,
      onReclassify = { libraryViewModel.reclassify(detail) },
      onPublication = { libraryViewModel.togglePublication(detail) },
      onOpenSharePoster = { showSharePoster = true },
      onProcess = { action -> libraryViewModel.processArticle(detail, action) },
      onDownloadOffline = { libraryViewModel.downloadOffline(detail) },
      onUpdateOffline = { libraryViewModel.updateOffline(detail.id) },
      onDeleteOffline = { libraryViewModel.deleteOffline(detail.id) },
      onDelete = { libraryViewModel.delete(detail) },
      onDeletePermanent = { libraryViewModel.deletePermanent(detail) },
      onRefresh = libraryViewModel::refreshDetail,
      onUpdateTitle = { title -> libraryViewModel.updateTitle(detail, title) },
      onSaveReadingPosition = { percentage -> libraryViewModel.saveReadingPosition(detail.id, percentage) },
      onDeepAnalysis = {
        libraryViewModel.loadDeepAnalysis(detail.id)
      },
      onDismissDeepAnalysis = { },
      onSubmitDeepAnalysis = { libraryViewModel.submitDeepAnalysis(detail.id) },
      onDeleteDeepAnalysis = { libraryViewModel.deleteDeepAnalysis(detail.id) },
      onRestoreDeepAnalysis = { version -> libraryViewModel.restoreDeepAnalysis(detail.id, version) },
      onLoadDeepAnalysisOffline = libraryViewModel::loadDeepAnalysisOffline,
    )
    state.loadingDetail -> ReaderLoadingScreen(
      sourceViewTitle = state.view.label,
      onBack = libraryViewModel::closeDetail,
    )
    detailError != null -> ErrorPage(detailError, libraryViewModel::closeDetail)
    else -> {
      // pagerState 提升到 Scaffold 外层，让底栏选中态与手势滑动共享同一状态。
      val pagerState = rememberPagerState(initialPage = state.view.ordinal, pageCount = { LibraryView.entries.size })
      Scaffold(
      containerColor = palette.listBackground,
      contentColor = MaterialTheme.colorScheme.onBackground,
      snackbarHost = { SnackbarHost(snackbarHostState) },
      topBar = {
        val selectedArchiveCategory = state.archiveCategories.firstOrNull { it.id == state.archiveCategoryId }
        val subtitle = libraryTopBarSubtitle(
          view = state.view,
          searchQuery = state.searchQuery,
          counts = state.counts,
          archiveCategory = selectedArchiveCategory,
          archiveCategoryCount = state.archiveCategoryCounts[state.archiveCategoryId?.toString()],
        )
        Surface(color = palette.canvasBackground) {
          Column(modifier = Modifier.windowInsetsPadding(WindowInsets.statusBars)) {
            Row(
              modifier = Modifier
                .fillMaxWidth()
                .height(46.dp)
                .padding(start = libraryListHorizontalRail, end = 8.dp),
              verticalAlignment = Alignment.CenterVertically,
              horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
              Image(
                painter = painterResource(R.drawable.brand_logo),
                contentDescription = "乾坤戒品牌标志",
                modifier = Modifier.size(24.dp),
              )
              Box(modifier = Modifier.weight(1f)) {
                Row(
                  modifier = Modifier
                    .fillMaxWidth()
                    .combinedClickable(
                      onClick = {},
                      onDoubleClick = { scope.launch { libraryListState.animateScrollToItem(0) } },
                      onLongClick = { moreExpanded = true },
                    ),
                  verticalAlignment = Alignment.CenterVertically,
                  horizontalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                  Text(
                    subtitle.label,
                    style = MaterialTheme.typography.titleMedium,
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Bold,
                    color = palette.inkPrimary,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                  )
                  subtitle.recordCount?.let { total ->
                    Text(
                      "$total 篇",
                      style = MaterialTheme.typography.labelMedium,
                      fontSize = 11.5.sp,
                      color = palette.inkMuted,
                    )
                  }
                }
              }
              if (isAuthenticated) {
                LibraryTopBarIcon(
                  icon = when (presentationMode) {
                    ArticleListPresentationMode.CompactList -> Icons.AutoMirrored.Outlined.ViewList
                    ArticleListPresentationMode.Card -> Icons.Outlined.ViewAgenda
                    ArticleListPresentationMode.Grid -> Icons.Outlined.ViewModule
                  },
                  contentDescription = "切换列表布局",
                  onClick = {
                    libraryLayoutViewModel.setPresentationMode(
                      when (presentationMode) {
                        ArticleListPresentationMode.CompactList -> ArticleListPresentationMode.Card
                        ArticleListPresentationMode.Card -> ArticleListPresentationMode.Grid
                        ArticleListPresentationMode.Grid -> ArticleListPresentationMode.CompactList
                      },
                    )
                  },
                )
                LibraryTopBarIcon(
                  icon = Icons.Outlined.Search,
                  contentDescription = "搜索",
                  onClick = { showLibrarySearch = true },
                )
                Box(
                  modifier = Modifier
                    .size(30.dp)
                    .clip(RoundedCornerShape(8.dp))
                    .background(palette.accentSoftPill)
                    .border(1.dp, palette.accentBorder, RoundedCornerShape(8.dp))
                    .clickable(onClick = ::openManualCollect),
                  contentAlignment = Alignment.Center,
                ) {
                  Icon(Icons.Outlined.Add, contentDescription = "快速采集", tint = palette.accentText, modifier = Modifier.size(17.dp))
                }
                Box {
                  LibraryTopBarIcon(
                    icon = Icons.Outlined.MoreVert,
                    contentDescription = "更多与设置",
                    onClick = { moreExpanded = true },
                    iconSize = 20.dp,
                  )
                  LibraryMoreMenu(
                    expanded = moreExpanded,
                    onDismissRequest = { moreExpanded = false },
                    anchorWidth = 30.dp,
                    activeJobCount = jobsState.activeJobCount,
                    onOpenTasks = { showTasks = true },
                    onOpenSettings = { showSettings = true },
                    onCheckUpdate = onManualUpdateCheck,
                    onOpenAbout = { showAbout = true },
                  )
                }
              } else {
                LibraryTopBarIcon(
                  icon = Icons.Outlined.Person,
                  contentDescription = "登录",
                  onClick = onRequestLogin,
                )
              }
            }
            HorizontalDivider(color = palette.hairline, thickness = 0.8.dp)
          }
        }
      },
      bottomBar = {
        if (isAuthenticated) {
          // 滑动过半或松手瞬间 targetPage 已锁定目标页，选中态零延迟跟手。
          val activeBarPage = if (pagerState.isScrollInProgress) pagerState.targetPage else pagerState.currentPage
          QiankunjieCompactBottomBar(
            collapsed = bottomBarCollapsed,
            trailing = {
              AnimatedVisibility(
                visible = shouldShowFloatingCollectButton(isAuthenticated, floatingCollectEnabled),
                enter = fadeIn() + scaleIn(initialScale = 0.72f),
                exit = fadeOut() + scaleOut(targetScale = 0.72f),
              ) {
                val iconRotation by animateFloatAsState(
                  targetValue = if (showManualCollect) 45f else 0f,
                  animationSpec = spring(stiffness = 620f),
                  label = "collectFabIconRotation",
                )
                Box(
                  modifier = Modifier
                    .size(48.dp)
                    .clip(RoundedCornerShape(18.dp))
                    .background(palette.accentGold)
                    .border(1.dp, palette.accentBorder, RoundedCornerShape(18.dp))
                    .clickable(onClick = ::openManualCollect),
                  contentAlignment = Alignment.Center,
                ) {
                  Icon(
                    Icons.Outlined.Add,
                    contentDescription = "悬浮采集",
                    tint = palette.onAccentGold,
                    modifier = Modifier.size(22.dp).graphicsLayer { rotationZ = iconRotation },
                  )
                }
              }
            },
          ) {
            LibraryView.entries.forEach { item ->
              val count = state.badgeCounts[item] ?: 0
              CompactBottomBarItem(
                label = item.shortLabel,
                icon = when (item) {
                  LibraryView.Published -> Icons.Outlined.Public
                  LibraryView.Inbox -> Icons.Outlined.Inbox
                  LibraryView.Favorites -> if (activeBarPage == item.ordinal) Icons.Filled.Star else Icons.Outlined.StarBorder
                  LibraryView.Archive -> Icons.Outlined.Inventory2
                },
                selected = activeBarPage == item.ordinal && state.searchQuery.isBlank(),
                refreshing = state.refreshing && state.view == item,
                badgeCount = count,
                modifier = Modifier.weight(1f),
                onClick = {
                  when (libraryTabInteraction(state.view, item, isDoubleTap = false)) {
                    LibraryTabInteraction.Select -> {
                      libraryViewModel.select(item)
                      scope.launch {
                        pagerState.animateScrollToPage(
                          item.ordinal,
                          animationSpec = tween(durationMillis = 220, easing = androidx.compose.animation.core.FastOutSlowInEasing),
                        )
                      }
                    }
                    LibraryTabInteraction.ScrollToStart -> {
                      libraryViewModel.markViewSeen(item)
                      scope.launch { libraryListState.animateScrollToItem(0) }
                    }
                    LibraryTabInteraction.Refresh -> Unit
                  }
                },
              )
            }
          }
        }
      },
    ) { padding ->
      LaunchedEffect(state.view) {
        if (pagerState.currentPage != state.view.ordinal && !pagerState.isScrollInProgress) pagerState.scrollToPage(state.view.ordinal)
      }
      LaunchedEffect(pagerState) {
        snapshotFlow { pagerState.settledPage }.collect { page ->
          LibraryView.entries.getOrNull(page)?.takeIf { it != state.view }?.let(libraryViewModel::select)
        }
      }
      Box(modifier = Modifier.fillMaxSize()) {
      HorizontalPager(
        state = pagerState,
        modifier = Modifier.fillMaxSize(),
        userScrollEnabled = isLibraryPagerUserScrollEnabled(categoryStripPressed),
        beyondViewportPageCount = if (isDarkAppearance) 1 else libraryInteractionMetrics.pagerBeyondViewportPageCount,
      ) { page ->
        val renderedView = LibraryView.entries[page]
        val renderedState = tabContentStates[renderedView] ?: state.takeIf { renderedView == state.view }
          ?: state.copy(view = renderedView, articles = emptyList(), loading = false, refreshing = false, error = null)
        key(renderedView, username) {
        LibraryList(
          state = renderedState, collectUrls = collectState.urls, collectSelectedUrl = collectState.selectedUrl,
          collectSubmitting = collectState.submitting, collectMessage = collectState.message, activeJobCount = jobsState.activeJobCount,
          onOpenTasks = { showTasks = true },
          onEmptyAction = {
            if (renderedView == LibraryView.Inbox) openManualCollect()
            else libraryViewModel.select(LibraryView.Inbox)
          },
          onSort = libraryViewModel::selectSort, onToggleSortOrder = libraryViewModel::toggleSortOrder,
          onResetSort = libraryViewModel::resetSort, sortOrder = state.sortOrder, presentationMode = presentationMode,
          onPresentationModeChange = libraryLayoutViewModel::setPresentationMode, onArchiveSources = libraryViewModel::selectArchiveSources, onArchiveTags = libraryViewModel::selectArchiveTags, onArchiveCategory = libraryViewModel::selectArchiveCategory,
          onBulkToolbarAction = libraryViewModel::runBulkToolbarAction,
          onBulkCategoryAi = libraryViewModel::runBulkCategoryAi,
          onAssignCategory = libraryViewModel::assignCategoryToArticles,
          onCreateCategory = libraryViewModel::createCategoryForAssignment,
          onAssigned = onCategoryAssigned,
          onOpenCategoryManagement = { showCategoryManagement = true },
          onRetryCategories = libraryViewModel::prepareArchiveCategories,
          onPrepareArchiveCategories = libraryViewModel::prepareArchiveCategories,
          onDownloadBulkExport = libraryViewModel::downloadBulkExport,
          onClearBulkResult = libraryViewModel::clearBulkResult,
          onDismissBulkExport = libraryViewModel::dismissBulkExportJob,
          onCategoryStripPressedChanged = { pressed -> categoryStripPressed = pressed },
          onRefresh = ::refreshListPreservingPosition, onLoadMore = libraryViewModel::loadMore, onOpen = { id -> lastOpenedArticleId = id; readingJournalViewModel.recordOpen(id); libraryViewModel.open(id) },
          activeArticleId = lastOpenedArticleId,
          onLongPress = { longPressedArticle = it }, onSelectCollectUrl = collectViewModel::select, onSubmitCollect = collectViewModel::submit,
          batchState = batchStates[renderedView] ?: LibraryBatchState(),
          onBatchStateChange = { next -> batchStates[renderedView] = next },
          isActivePage = renderedView == state.view,
          onScrollCollapse = { deltaDown, atTop, atEnd ->
            if (renderedView == state.view) {
              bottomBarCollapsed = bottomBarCollapseController.onScroll(
                deltaDownPx = deltaDown,
                scrollY = if (atTop) 0 else 100,
                scrollPercentage = if (atEnd) 0.99f else 0f,
              )
            }
          },
          listState = listStateFor(renderedView), modifier = Modifier.padding(top = padding.calculateTopPadding()),
        )
        }
      }
        state.deleteProgress?.let { progress ->
          DeleteProgressBar(
            progress = progress,
            modifier = Modifier
              .align(Alignment.TopCenter)
              .padding(top = 8.dp, start = 14.dp, end = 14.dp),
          )
        }
      }
    }
    }
  }

  state.processingError?.let { message ->
    QiankunjieAlertDialog(
      onDismissRequest = libraryViewModel::clearProcessingError,
      icon = { Icon(Icons.Outlined.ErrorOutline, contentDescription = null, tint = MaterialTheme.colorScheme.error) },
      title = { Text("文章处理失败") },
      text = { Text(message, color = MaterialTheme.colorScheme.onSurfaceVariant) },
      confirmButton = { Button(onClick = libraryViewModel::clearProcessingError) { Text("知道了") } },
    )
  }
  if (showTasks) CollectJobsDialog(
    onDismiss = { showTasks = false },
    onOpenArticle = { id -> showTasks = false; lastOpenedArticleId = id; readingJournalViewModel.recordOpen(id); libraryViewModel.open(id) },
    viewModel = jobsViewModel,
  )
  longPressedArticle?.let { article ->
    ArticleLongPressSheet(
      article = article,
      onDismiss = { longPressedArticle = null },
      onFavorite = { libraryViewModel.toggleFavoriteCard(article); longPressedArticle = null },
      onArchive = {
        longPressedArticle = null
        if (article.isArchived) libraryViewModel.toggleArchiveCard(article)
        else {
          libraryViewModel.prepareArchiveCategories()
          archiveCategoryTarget = ArchiveCategoryTarget.Card(article)
        }
      },
      onDelete = { libraryViewModel.deleteCard(article); longPressedArticle = null },
      isPublished = article.isPublished,
      submitting = false,
      onUnpublish = {
        libraryViewModel.unpublishCard(article)
        longPressedArticle = null
      },
      onDeletePermanent = {
        longPressedArticle = null
        pendingPurgeCard = article
      },
    )
  }
  pendingPurgeCard?.let { article ->
    QiankunjieAlertDialog(
      onDismissRequest = { pendingPurgeCard = null },
      icon = { Icon(Icons.Outlined.DeleteForever, contentDescription = null, tint = MaterialTheme.colorScheme.error) },
      title = { Text("彻底删除「${article.displayTitle}」？") },
      text = {
        Text("正文、媒体引用和元数据会从服务器彻底清除，此操作无法恢复。", color = MaterialTheme.colorScheme.onSurfaceVariant)
      },
      confirmButton = {
        Button(
          onClick = {
            val target = article
            pendingPurgeCard = null
            libraryViewModel.deletePermanentCard(target)
          },
          colors = androidx.compose.material3.ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.error),
        ) { Text("彻底删除") }
      },
      dismissButton = { TextButton(onClick = { pendingPurgeCard = null }) { Text("取消") } },
    )
  }
  archiveCategoryTarget?.let { target ->
    ArchiveCategoryPickerSheet(
      categories = state.archiveCategories,
      recentCategories = state.recentArchiveCategories,
      loading = state.archiveCategoriesLoading,
      error = state.archiveCategoriesError,
      onRetry = libraryViewModel::prepareArchiveCategories,
      onDismiss = { archiveCategoryTarget = null },
      onArchiveWithAi = {
        archiveCategoryTarget = null
        when (target) {
          is ArchiveCategoryTarget.Card -> libraryViewModel.toggleArchiveCard(target.article)
          is ArchiveCategoryTarget.Detail -> libraryViewModel.toggleArchive(target.article)
        }
      },
      onAssign = { category ->
        when (target) {
          is ArchiveCategoryTarget.Card -> libraryViewModel.assignCategoryToArticle(target.article.id, category, archiveIfNeeded = true)
          is ArchiveCategoryTarget.Detail -> libraryViewModel.assignCategoryToArticle(target.article.id, category, archiveIfNeeded = true)
        }
      },
      onCreateCategory = libraryViewModel::createCategoryForAssignment,
      onAssigned = onCategoryAssigned,
    )
  }
  if (showManualCollect) ManualCollectDialog(
    sessionId = manualCollectSessionId,
    initialUrl = manualCollectInitialUrl,
    onDismiss = { showManualCollect = false; manualCollectInitialUrl = "" },
    viewModel = collectViewModel,
    recentJobTitle = jobsState.jobs.firstOrNull()?.let { it.title ?: it.normalizedUrl },
    recentJobStatus = jobsState.jobs.firstOrNull()?.let { collectJobStatusPresentation(it.status).label },
  )
  if (showAbout) QiankunjieAlertDialog(
    onDismissRequest = { showAbout = false },
    icon = { Icon(Icons.Outlined.Info, contentDescription = null, tint = MaterialTheme.colorScheme.primary) },
    title = { Text("关于乾坤戒") },
    text = {
      Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text("乾坤戒 Storing", style = MaterialTheme.typography.titleSmall)
        Text("版本 ${BuildConfig.VERSION_NAME} (${BuildConfig.VERSION_CODE})", color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodySmall)
        Text("AI 驱动的个人稍后阅读平台，支持智能摘要、自动分类和标签。", color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodySmall)
      }
    },
    confirmButton = { TextButton(onClick = { showAbout = false }) { Text("知道了") } },
  )
}

@Composable
@OptIn(ExperimentalMaterial3Api::class)
private fun ManualCollectDialog(
  sessionId: Int,
  initialUrl: String,
  onDismiss: () -> Unit,
  viewModel: ShareCollectViewModel,
  recentJobTitle: String? = null,
  recentJobStatus: String? = null,
) {
  val state by viewModel.state.collectAsStateWithLifecycle()
  val context = LocalContext.current
  var url by rememberSaveable(sessionId, initialUrl) { mutableStateOf(initialUrl) }
  var submittedByThisDialog by rememberSaveable(sessionId) { mutableStateOf(false) }
  val messageColor = if (state.submissionAccepted) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.error
  val sheetState = androidx.compose.material3.rememberModalBottomSheetState(skipPartiallyExpanded = true)
  fun submit() {
    submittedByThisDialog = true
    viewModel.submitManual(url)
  }
  LaunchedEffect(submittedByThisDialog, state.submissionAccepted) {
    if (shouldDismissManualCollectDialog(submittedByThisDialog, state.submissionAccepted)) onDismiss()
  }
  val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  val clipboardText = remember {
    context.getSystemService(ClipboardManager::class.java)?.primaryClip
      ?.takeIf { it.itemCount > 0 }
      ?.getItemAt(0)
      ?.coerceToText(context)
  }
  val clipboardUrl = remember { ManualCollectUrl.fromClipboardText(clipboardText).orEmpty() }
  androidx.compose.material3.ModalBottomSheet(
    onDismissRequest = onDismiss,
    sheetState = sheetState,
    containerColor = palette.elevatedSurface,
    shape = RoundedCornerShape(topStart = 22.dp, topEnd = 22.dp),
    dragHandle = {
      Column(modifier = Modifier.fillMaxWidth()) {
        Box(
          modifier = Modifier
            .fillMaxWidth()
            .height(1.dp)
            .background(
              Brush.horizontalGradient(
                listOf(Color.Transparent, palette.accentBorder, Color.Transparent),
              ),
            ),
        )
        Box(modifier = Modifier.fillMaxWidth().height(18.dp), contentAlignment = Alignment.Center) {
          Box(
            modifier = Modifier
              .size(width = 32.dp, height = 3.5.dp)
              .background(palette.hairlineStrong, RoundedCornerShape(99.dp)),
          )
        }
      }
    },
  ) {
    QuickCollectSheetContent(
      url = url,
      onUrlChange = { url = it },
      clipboardUrl = clipboardUrl,
      submitting = state.submitting,
      message = state.message,
      submissionAccepted = state.submissionAccepted,
      onSubmit = ::submit,
      onDismiss = onDismiss,
      onPasteFromClipboard = {
        val clipboard = context.getSystemService(ClipboardManager::class.java)
        url = ManualCollectUrl.fromClipboardText(
          clipboard?.primaryClip?.takeIf { it.itemCount > 0 }?.getItemAt(0)?.coerceToText(context),
        ).orEmpty()
      },
      recentJobTitle = recentJobTitle,
      recentJobStatus = recentJobStatus,
    )
  }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun CollectJobsDialog(
  onDismiss: () -> Unit,
  onOpenArticle: (Int) -> Unit,
  viewModel: CollectJobsViewModel,
) {
  val state by viewModel.state.collectAsStateWithLifecycle()
  val sheetState = androidx.compose.material3.rememberModalBottomSheetState(skipPartiallyExpanded = true)
  androidx.compose.material3.ModalBottomSheet(
    onDismissRequest = onDismiss,
    sheetState = sheetState,
    containerColor = com.idickies.storing.ui.theme.QiankunjieTheme.palette.listBackground,
  ) {
    CollectJobsSheetContent(
      state = state,
      onClearFinished = { viewModel.clearFinished() },
      onRetry = { id -> viewModel.retry(id) },
      onOpenArticle = onOpenArticle,
    )
  }
}

/** 采集任务面板的纯内容：不依赖 ViewModel，便于 UILab 直接渲染生产样式。 */
@Composable
internal fun CollectJobsSheetContent(
  state: com.idickies.storing.collect.CollectJobsUiState,
  onClearFinished: () -> Unit,
  onRetry: (Int) -> Unit,
  onOpenArticle: (Int) -> Unit,
) {
  Column(modifier = Modifier.fillMaxWidth()) {
    Row(
      modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 8.dp),
      horizontalArrangement = Arrangement.SpaceBetween,
      verticalAlignment = Alignment.CenterVertically,
    ) {
      Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
        Text("采集任务", style = MaterialTheme.typography.titleMedium)
        if (state.activeJobCount > 0) {
          Surface(color = MaterialTheme.colorScheme.primaryContainer, shape = MaterialTheme.shapes.small) {
            Text("${state.activeJobCount} 进行中", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onPrimaryContainer, modifier = Modifier.padding(horizontal = 8.dp, vertical = 3.dp))
          }
        }
      }
      if (state.jobs.any { it.isTerminal }) {
        val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
        TextButton(onClick = onClearFinished) {
          Icon(Icons.Outlined.DeleteSweep, contentDescription = null, tint = palette.inkSecondary, modifier = Modifier.size(16.dp))
          Spacer(Modifier.size(4.dp))
          Text("清理已完成", fontSize = 12.5.sp, color = palette.inkSecondary)
        }
      }
    }
    when {
      state.loading -> Box(Modifier.fillMaxWidth().height(120.dp), contentAlignment = Alignment.Center) { CircularProgressIndicator(modifier = Modifier.size(24.dp)) }
      state.error != null && state.jobs.isEmpty() -> Text(state.error ?: "加载失败", color = MaterialTheme.colorScheme.error, modifier = Modifier.padding(20.dp))
      state.jobs.isEmpty() -> EmptyCollectJobs()
      else -> LazyColumn(
        modifier = Modifier.fillMaxWidth().heightIn(max = 420.dp),
        contentPadding = PaddingValues(horizontal = 16.dp, vertical = 4.dp),
        verticalArrangement = Arrangement.spacedBy(6.dp),
      ) {
        items(state.jobs, key = { it.id }) { job ->
          CompactCollectJobRow(job = job, onRetry = { onRetry(job.id) }, onOpenArticle = { job.articleId?.let(onOpenArticle) })
        }
      }
    }
    Spacer(Modifier.height(24.dp))
  }
}

@Composable
private fun EmptyCollectJobs() {
  Column(
    modifier = Modifier.fillMaxWidth().padding(vertical = 18.dp),
    horizontalAlignment = Alignment.CenterHorizontally,
    verticalArrangement = Arrangement.spacedBy(8.dp),
  ) {
    Icon(Icons.Outlined.TaskAlt, contentDescription = null, modifier = Modifier.size(36.dp), tint = MaterialTheme.colorScheme.primary)
    Text("还没有来自 Android 的采集任务", style = MaterialTheme.typography.titleSmall)
    Text("从浏览器或其他应用分享网页后，进度会显示在这里。", color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodyMedium)
  }
}

@Composable
internal fun CompactCollectJobRow(
  job: MobileCollectJob,
  onRetry: () -> Unit,
  onOpenArticle: () -> Unit,
) {
  val status = collectJobStatusPresentation(job.status)
  val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  Surface(
    modifier = Modifier.fillMaxWidth(),
    color = palette.elevatedSurface,
    shape = RoundedCornerShape(12.dp),
    border = androidx.compose.foundation.BorderStroke(1.dp, palette.hairline),
  ) {
    Row(
      modifier = Modifier.padding(horizontal = 12.dp, vertical = 10.dp),
      horizontalArrangement = Arrangement.spacedBy(10.dp),
      verticalAlignment = Alignment.CenterVertically,
    ) {
      Icon(
        status.icon,
        contentDescription = null,
        tint = status.iconColor(),
        modifier = Modifier.size(20.dp),
      )
      Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Text(job.title ?: job.normalizedUrl, style = MaterialTheme.typography.bodyMedium, maxLines = 1, overflow = TextOverflow.Ellipsis)
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
          Text(status.label, style = MaterialTheme.typography.labelSmall, color = status.iconColor())
          Text(collectStageLabel(job.stage), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        job.errorSummary?.let { error ->
          Text(error, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.error, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
      }
      if (job.status == "failed") {
        androidx.compose.material3.IconButton(onClick = onRetry, modifier = Modifier.size(32.dp)) {
          Icon(Icons.Outlined.Replay, contentDescription = "重新采集", modifier = Modifier.size(18.dp), tint = MaterialTheme.colorScheme.primary)
        }
      }
      if (job.articleId != null) {
        androidx.compose.material3.IconButton(onClick = onOpenArticle, modifier = Modifier.size(32.dp)) {
          Icon(Icons.AutoMirrored.Outlined.OpenInNew, contentDescription = "打开文章", modifier = Modifier.size(18.dp), tint = MaterialTheme.colorScheme.primary)
        }
      }
    }
  }
}

private data class CollectJobStatusPresentation(
  val label: String,
  val icon: ImageVector,
  val tone: CollectJobTone,
) {
  @Composable fun containerColor() = com.idickies.storing.ui.theme.QiankunjieTheme.palette.elevatedSurface

  @Composable fun iconContainerColor() = collectJobBackground(tone, com.idickies.storing.ui.theme.QiankunjieTheme.palette)

  @Composable fun iconColor() = collectJobForeground(tone, com.idickies.storing.ui.theme.QiankunjieTheme.palette)
}

internal enum class CollectJobTone { Progress, Success, Error }

internal fun collectJobForeground(
  tone: CollectJobTone,
  palette: com.idickies.storing.ui.theme.QiankunjiePalette,
): Color = when (tone) {
  CollectJobTone.Progress -> palette.accentText
  CollectJobTone.Success -> palette.accentJade
  CollectJobTone.Error -> palette.errorText
}

internal fun collectJobBackground(
  tone: CollectJobTone,
  palette: com.idickies.storing.ui.theme.QiankunjiePalette,
): Color = when (tone) {
  CollectJobTone.Progress -> palette.accentSoftPill
  CollectJobTone.Success -> palette.accentJade.copy(alpha = 0.12f)
  CollectJobTone.Error -> palette.semanticError.copy(alpha = 0.12f)
}

private fun collectJobStatusPresentation(status: String): CollectJobStatusPresentation = when (status) {
  "completed" -> CollectJobStatusPresentation("已保存到收件箱", Icons.Outlined.CheckCircle, CollectJobTone.Success)
  "failed" -> CollectJobStatusPresentation("采集失败", Icons.Outlined.ErrorOutline, CollectJobTone.Error)
  else -> CollectJobStatusPresentation("正在采集", Icons.Outlined.Sync, CollectJobTone.Progress)
}

private sealed interface ArchiveCategoryTarget {
  data class Card(val article: ArticleCard) : ArchiveCategoryTarget
  data class Detail(val article: ArticleDetail) : ArchiveCategoryTarget
}

@Composable
private fun ArchiveCategoryPickerSheet(
  categories: List<ArticleCategory>,
  recentCategories: List<ArticleCategory>,
  loading: Boolean,
  error: String?,
  onRetry: () -> Unit,
  onDismiss: () -> Unit,
  onArchiveWithAi: () -> Unit,
  onAssign: suspend (ArticleCategory) -> CategoryAssignmentResult,
  onCreateCategory: suspend (CategoryMutationRequest) -> CategoryCreationResult,
  onAssigned: (String) -> Unit,
) {
  CategoryAssignmentSheet(
    title = "归档到哪里？",
    subtitle = "分类只用于归档文章。选择分类后，文章会移入「归档」；也可以让 AI 判断。",
    categories = categories,
    recentCategories = recentCategories,
    currentCategoryId = null,
    loading = loading,
    loadError = error,
    onRetry = onRetry,
    onDismissRequest = onDismiss,
    onSelectAi = onArchiveWithAi,
    onAssign = { categoryId ->
      val category = categories.firstOrNull { it.id == categoryId }
      if (category != null) onAssign(category) else CategoryAssignmentResult.Failure("分类已失效，请刷新后重试")
    },
    onCreateCategory = onCreateCategory,
    onAssigned = onAssigned,
  )
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun ArticleLongPressSheet(
  article: com.idickies.storing.library.ArticleCard,
  onDismiss: () -> Unit,
  onFavorite: () -> Unit,
  onArchive: () -> Unit,
  onDelete: () -> Unit,
  isPublished: Boolean,
  submitting: Boolean,
  onUnpublish: () -> Unit,
  onDeletePermanent: () -> Unit,
) {
  val sheetState = androidx.compose.material3.rememberModalBottomSheetState(skipPartiallyExpanded = true)
  androidx.compose.material3.ModalBottomSheet(
    onDismissRequest = onDismiss,
    sheetState = sheetState,
    containerColor = MaterialTheme.colorScheme.surface,
  ) {
    Column(modifier = Modifier.fillMaxWidth().padding(bottom = 24.dp)) {
      Text(article.displayTitle, style = MaterialTheme.typography.titleSmall, maxLines = 2, overflow = TextOverflow.Ellipsis, modifier = Modifier.padding(horizontal = 24.dp, vertical = 8.dp))
      androidx.compose.material3.HorizontalDivider()
      Spacer(Modifier.height(4.dp))
      LongPressActionRow(icon = if (article.isFavorited) Icons.Filled.Star else Icons.Outlined.StarBorder, label = if (article.isFavorited) "取消收藏" else "收藏", tint = MaterialTheme.colorScheme.primary, onClick = onFavorite)
      LongPressActionRow(icon = if (article.isArchived) Icons.Outlined.MoveToInbox else Icons.Outlined.Archive, label = if (article.isArchived) "移回收件箱" else "归档并分类", tint = MaterialTheme.colorScheme.primary, onClick = onArchive)
      if (isPublished) LongPressActionRow(icon = Icons.AutoMirrored.Outlined.Label, label = "取消发布", tint = MaterialTheme.colorScheme.primary, onClick = onUnpublish)
      LongPressActionRow(icon = Icons.Outlined.DeleteOutline, label = "删除", tint = MaterialTheme.colorScheme.error, onClick = onDelete)
      LongPressActionRow(icon = Icons.Outlined.DeleteForever, label = "彻底删除", tint = MaterialTheme.colorScheme.error, onClick = onDeletePermanent)
    }
  }
}

@Composable
private fun LongPressActionRow(icon: androidx.compose.ui.graphics.vector.ImageVector, label: String, tint: androidx.compose.ui.graphics.Color, onClick: () -> Unit) {
  Row(
    modifier = Modifier.fillMaxWidth().clickable(onClick = onClick).padding(horizontal = 24.dp, vertical = 14.dp),
    horizontalArrangement = Arrangement.spacedBy(16.dp),
    verticalAlignment = Alignment.CenterVertically,
  ) {
    Icon(icon, contentDescription = label, tint = tint, modifier = Modifier.size(22.dp))
    Text(label, style = MaterialTheme.typography.bodyLarge, color = tint)
  }
}

// (removed dead helper)

private fun collectStageLabel(stage: String): String = when (stage.lowercase()) {
  "queued" -> "等待开始"
  "capture", "capturing" -> "正在抓取内容"
  "processing" -> "正在整理文章"
  "summarizing", "summary" -> "正在生成摘要"
  "completed", "done" -> "已完成"
  "failed", "failure", "error" -> "抓取失败"
  else -> stage.ifBlank { "等待处理" }
}

@Composable
internal fun LibraryCatChip(
  label: String,
  selected: Boolean,
  dotColor: Color? = null,
  onClick: () -> Unit,
) {
  val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  Row(
    modifier = Modifier
      .height(libraryCategoryChipHeight)
      .clip(RoundedCornerShape(7.dp))
      .background(if (selected) palette.accentSoftPill else palette.elevatedSurface)
      .border(
        width = 1.dp,
        color = if (selected) palette.accentBorder else palette.hairline,
        shape = RoundedCornerShape(7.dp),
      )
      .clickable(onClick = onClick)
      .padding(horizontal = 10.dp),
    horizontalArrangement = Arrangement.spacedBy(5.dp),
    verticalAlignment = Alignment.CenterVertically,
  ) {
    dotColor?.let {
      Box(modifier = Modifier.size(6.dp).background(it, CircleShape))
    }
    Text(
      label,
      fontSize = 11.sp,
      fontWeight = if (selected) FontWeight.SemiBold else FontWeight.Medium,
      color = if (selected) palette.accentText else palette.inkSecondary,
      maxLines = 1,
    )
  }
}

@Composable
internal fun LibraryToolChip(
  label: String,
  leading: ImageVector? = null,
  trailing: ImageVector? = null,
  onClick: () -> Unit,
) {
  val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  Row(
    modifier = Modifier
      .height(32.dp)
      .clip(RoundedCornerShape(7.dp))
      .background(palette.elevatedSurface)
      .border(1.dp, palette.hairline, RoundedCornerShape(7.dp))
      .clickable(onClick = onClick)
      .padding(horizontal = 9.dp),
    horizontalArrangement = Arrangement.spacedBy(5.dp),
    verticalAlignment = Alignment.CenterVertically,
  ) {
    leading?.let { Icon(it, contentDescription = null, tint = palette.inkSecondary, modifier = Modifier.size(14.dp)) }
    Text(label, fontSize = 11.sp, fontWeight = FontWeight.Medium, color = palette.inkSecondary, maxLines = 1)
    trailing?.let { Icon(it, contentDescription = null, tint = palette.inkMuted, modifier = Modifier.size(12.dp)) }
  }
}

@Composable
internal fun LibraryTopBarIcon(
  icon: ImageVector,
  contentDescription: String,
  onClick: () -> Unit,
  hitSize: androidx.compose.ui.unit.Dp = 30.dp,
  iconSize: androidx.compose.ui.unit.Dp = 18.dp,
) {
  val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  IconButton(onClick = onClick, modifier = Modifier.size(hitSize)) {
    Icon(icon, contentDescription = contentDescription, tint = palette.inkSecondary, modifier = Modifier.size(iconSize))
  }
}

/** 批量选择状态按 Tab 独立保存，切换页面时自动清理，避免离屏页残余状态截获返回键。 */
internal data class LibraryBatchState(
  val batchMode: Boolean = false,
  val bulkMenuExpanded: Boolean = false,
  val selectedIds: Set<Int> = emptySet(),
  val categoryPickerOpen: Boolean = false,
  val archivePickerOpen: Boolean = false,
)

@Composable
@OptIn(ExperimentalMaterial3Api::class)
private fun LibraryList(
  state: com.idickies.storing.library.LibraryUiState,
  collectUrls: List<String>,
  collectSelectedUrl: String?,
  collectSubmitting: Boolean,
  collectMessage: String?,
  activeJobCount: Int,
  onOpenTasks: () -> Unit,
  onEmptyAction: () -> Unit,
  onSort: (LibrarySort) -> Unit,
  onToggleSortOrder: () -> Unit,
  onResetSort: () -> Unit,
  sortOrder: String,
  presentationMode: ArticleListPresentationMode,
  onPresentationModeChange: (ArticleListPresentationMode) -> Unit,
  onArchiveSources: (Set<String>) -> Unit,
  onArchiveTags: (List<String>) -> Unit,
  onArchiveCategory: (Int?) -> Unit,
  onBulkToolbarAction: (BulkToolbarAction, Set<Int>) -> Unit,
  onBulkCategoryAi: (Set<Int>) -> Unit,
  onAssignCategory: suspend (Set<Int>, ArticleCategory, Boolean) -> CategoryAssignmentResult,
  onCreateCategory: suspend (CategoryMutationRequest) -> CategoryCreationResult,
  onAssigned: (String) -> Unit,
  onOpenCategoryManagement: () -> Unit,
  onRetryCategories: () -> Unit,
  onPrepareArchiveCategories: () -> Unit,
  onDownloadBulkExport: () -> Unit,
  onClearBulkResult: () -> Unit,
  onDismissBulkExport: () -> Unit,
  onCategoryStripPressedChanged: (Boolean) -> Unit,
  onRefresh: () -> Unit,
  onLoadMore: () -> Unit,
  onOpen: (Int) -> Unit,
  onLongPress: (com.idickies.storing.library.ArticleCard) -> Unit,
  onSelectCollectUrl: (String) -> Unit,
  onSubmitCollect: () -> Unit,
  activeArticleId: Int? = null,
  batchState: LibraryBatchState = LibraryBatchState(),
  onBatchStateChange: (LibraryBatchState) -> Unit = {},
  isActivePage: Boolean = true,
  onScrollCollapse: (deltaDownPx: Float, atTop: Boolean, atEnd: Boolean) -> Unit = { _, _, _ -> },
  listState: LazyStaggeredGridState,
  modifier: Modifier = Modifier,
) {
  val isDarkAppearance = isQiankunjieDarkTheme()
  val listPalette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  val batchMode = batchState.batchMode
  val bulkMenuExpanded = batchState.bulkMenuExpanded
  val selectedArticleIds = batchState.selectedIds
  val batchCategoryPickerOpen = batchState.categoryPickerOpen
  val batchArchivePickerOpen = batchState.archivePickerOpen
  fun updateBatch(transform: (LibraryBatchState) -> LibraryBatchState) {
    onBatchStateChange(transform(batchState))
  }
  LaunchedEffect(state.articles) {
    val available = state.articles.map { it.id }.toSet()
    if (selectedArticleIds.any { it !in available }) {
      updateBatch { it.copy(selectedIds = it.selectedIds intersect available) }
    }
  }
  LaunchedEffect(isActivePage) {
    if (!isActivePage && batchState != LibraryBatchState()) updateBatch { LibraryBatchState() }
  }
  val collapseCallback = rememberUpdatedState(onScrollCollapse)
  val activePageState = rememberUpdatedState(isActivePage)
  val collapseConnection = remember(listState) {
    object : NestedScrollConnection {
      override fun onPostScroll(
        consumed: Offset,
        available: Offset,
        source: NestedScrollSource,
      ): Offset {
        if (source == NestedScrollSource.UserInput && consumed.y != 0f && activePageState.value) {
          val info = listState.layoutInfo
          val atTop = listState.firstVisibleItemIndex == 0 && listState.firstVisibleItemScrollOffset < 40
          val lastVisible = info.visibleItemsInfo.lastOrNull()?.index ?: -1
          val atEnd = lastVisible >= 0 && lastVisible >= info.totalItemsCount - 1
          collapseCallback.value(-consumed.y, atTop, atEnd)
        }
        return Offset.Zero
      }
    }
  }
  val lastVisibleItemIndex by remember { derivedStateOf { listState.layoutInfo.visibleItemsInfo.lastOrNull()?.index ?: -1 } }
  LaunchedEffect(lastVisibleItemIndex, state.articles.size, state.hasMore, state.loadingMore, state.fromCache) {
    if (!state.loadingMore && !state.fromCache && shouldLoadMore(lastVisibleItemIndex, listState.layoutInfo.totalItemsCount, state.hasMore)) onLoadMore()
  }
  val handleArticleLongPress: (com.idickies.storing.library.ArticleCard) -> Unit = { article ->
    if (batchMode && selectedArticleIds.isNotEmpty()) {
      updateBatch { it.copy(bulkMenuExpanded = true) }
    } else {
      updateBatch { it.copy(batchMode = true, selectedIds = setOf(article.id)) }
    }
  }
  suspend fun assignSelectedToCategory(categoryId: Int, archiveIfNeeded: Boolean): CategoryAssignmentResult {
    val category = state.archiveCategories.firstOrNull { it.id == categoryId }
      ?: return CategoryAssignmentResult.Failure("分类已失效，请刷新后重试")
    val requestedIds = selectedArticleIds
    val result = onAssignCategory(requestedIds, category, archiveIfNeeded)
    val remaining = remainingCategoryAssignmentIds(requestedIds, result)
    updateBatch {
      if (result.closesSheet) LibraryBatchState()
      else it.copy(selectedIds = remaining)
    }
    return result
  }
  val bulkBar: @Composable (Boolean) -> Unit = { selecting ->
    AndroidBulkActionBar(
      view = state.view,
      isSelecting = selecting,
      menuExpanded = bulkMenuExpanded,
      selectedIds = selectedArticleIds,
      selectedArticles = state.articles.filter { it.id in selectedArticleIds },
      runningAction = state.bulkRunningAction,
      result = state.bulkResult,
      exportJob = state.bulkExportJob,
      downloadingExport = state.bulkExportDownloading,
      onEnter = { updateBatch { it.copy(batchMode = true) } },
      onExit = { updateBatch { LibraryBatchState() } },
      onMenuExpandedChange = { expanded -> updateBatch { it.copy(bulkMenuExpanded = expanded) } },
      onToggle = { id -> updateBatch { it.copy(selectedIds = toggleArchiveBatchSelection(it.selectedIds, id)) } },
      onSelectAll = { updateBatch { it.copy(selectedIds = state.articles.map { article -> article.id }.toSet()) } },
      onInvert = { updateBatch { it.copy(selectedIds = state.articles.map { article -> article.id }.toSet() - it.selectedIds) } },
      onAction = { action, ids ->
        when (action) {
          BulkToolbarAction.SetCategory -> {
            updateBatch { it.copy(bulkMenuExpanded = false, categoryPickerOpen = true) }
            onPrepareArchiveCategories()
          }
          BulkToolbarAction.Archive -> {
            updateBatch { it.copy(bulkMenuExpanded = false, archivePickerOpen = true) }
            onPrepareArchiveCategories()
          }
          else -> {
            updateBatch { it.copy(bulkMenuExpanded = false) }
            onBulkToolbarAction(action, ids)
          }
        }
      },
      onDismissResult = onClearBulkResult,
      onDownloadExport = onDownloadBulkExport,
      onDismissExportJob = onDismissBulkExport,
    )
  }
  Column(modifier = modifier.fillMaxSize().nestedScroll(collapseConnection)) {
    AnimatedVisibility(
      visible = batchMode,
      enter = androidx.compose.animation.expandVertically(expandFrom = Alignment.Top) + fadeIn(),
      exit = androidx.compose.animation.shrinkVertically(shrinkTowards = Alignment.Top) + fadeOut(),
    ) {
      bulkBar(true)
    }
    PullToRefreshBox(
      isRefreshing = state.refreshing,
      onRefresh = onRefresh,
      modifier = Modifier.weight(1f).fillMaxWidth(),
    ) {
    LazyVerticalStaggeredGrid(
      columns = StaggeredGridCells.Fixed(if (usesMasonryGrid(presentationMode)) 2 else 1),
      modifier = Modifier.fillMaxSize().background(listPalette.listBackground),
      state = listState,
      contentPadding = PaddingValues(
        start = libraryListHorizontalRail,
        end = libraryListHorizontalRail,
        top = 10.dp,
        bottom = 96.dp + WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding(),
      ),
      verticalItemSpacing = 8.dp,
      horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
    if (state.view == LibraryView.Archive || state.searchQuery.isNotBlank()) {
    item(span = StaggeredGridItemSpan.FullLine) {
      var sortExpanded by remember { mutableStateOf(false) }
      var sortAnchorWidth by remember { mutableStateOf(96.dp) }
      var sourceExpanded by remember { mutableStateOf(false) }
      var tagExpanded by remember { mutableStateOf(false) }
        Column(
          modifier = Modifier.fillMaxWidth(),
          verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
        if (ArchiveSourceFilter.isAvailableFor(state.view, state.searchQuery)) {
          Row(
            modifier = Modifier
              .fillMaxWidth()
              .pauseLibraryPagerWhilePressed(onCategoryStripPressedChanged)
              .horizontalScroll(rememberScrollState()),
            horizontalArrangement = Arrangement.spacedBy(6.dp),
            verticalAlignment = Alignment.CenterVertically,
          ) {
            LibraryCatChip(
              label = "全部",
              selected = state.archiveCategoryId == null,
              onClick = { onArchiveCategory(null) },
            )
            state.archiveCategories.forEach { category ->
              LibraryCatChip(
                label = category.name,
                selected = state.archiveCategoryId == category.id,
                dotColor = runCatching { Color(android.graphics.Color.parseColor(category.color)) }.getOrNull(),
                onClick = { onArchiveCategory(category.id) },
              )
            }
            Box(
              modifier = Modifier
                .height(libraryCategoryChipHeight)
                .clip(RoundedCornerShape(7.dp))
                .clickable(onClick = onOpenCategoryManagement)
                .padding(horizontal = 8.dp),
              contentAlignment = Alignment.Center,
            ) {
              Text("管理", fontSize = 11.sp, lineHeight = 14.sp, color = listPalette.accentText)
            }
          }
          if (state.archiveCategoriesLoading && state.archiveCategories.isEmpty()) {
            Text("正在加载分类…", color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodySmall)
          }
          state.archiveCategoriesError?.let { message ->
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
              Text(message, modifier = Modifier.weight(1f), color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodySmall)
              TextButton(onClick = onRetryCategories) { Text("重试分类") }
            }
          }
        }
        Row(
          modifier = Modifier.fillMaxWidth().height(libraryArchiveControlMetrics.toolbarHeight),
          horizontalArrangement = Arrangement.SpaceBetween,
          verticalAlignment = Alignment.CenterVertically,
        ) {
          // 批量激活时操作栏已吸顶到列表上方，这里不再重复渲染入口。
          if (!batchMode) bulkBar(false)
          if (!batchMode) Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
          if (state.view != LibraryView.Published && state.searchQuery.isBlank()) {
            val density = androidx.compose.ui.platform.LocalDensity.current
            Box(modifier = Modifier.onGloballyPositioned { coords ->
              sortAnchorWidth = with(density) { coords.size.width.toDp() }
            }) {
              LibraryToolChip(
                label = "排序",
                leading = Icons.AutoMirrored.Outlined.Sort,
                trailing = if (sortOrder == "desc") Icons.Outlined.ArrowDownward else Icons.Outlined.ArrowUpward,
                onClick = { sortExpanded = true },
              )
              LibrarySortMenu(
                expanded = sortExpanded,
                onDismissRequest = { sortExpanded = false },
                anchorWidth = sortAnchorWidth,
                view = state.view,
                selectedSort = state.sort,
                sortOrder = sortOrder,
                onSelectSort = onSort,
                onSelectSortOrder = { order -> if (order != sortOrder) onToggleSortOrder() },
                onReset = onResetSort,
              )
            }
          }
          if (ArchiveSourceFilter.isAvailableFor(state.view, state.searchQuery)) {
            Box {
              LibraryToolChip(
                label = "来源",
                leading = Icons.Outlined.FilterList,
                onClick = { sourceExpanded = true },
              )
              if (sourceExpanded) {
                LibrarySourceFilterSheet(
                  selected = state.archiveSource,
                  options = state.archiveSources,
                  onDismiss = { sourceExpanded = false },
                  onApply = onArchiveSources,
                )
              }
            }
            Box {
              LibraryToolChip(
                label = "标签",
                leading = Icons.AutoMirrored.Outlined.Label,
                onClick = { tagExpanded = true },
              )
              if (tagExpanded) {
                LibraryTagFilterSheet(
                  selected = state.archiveTagFilter,
                  options = state.archiveTags,
                  onDismiss = { tagExpanded = false },
                  onApply = onArchiveTags,
                )
              }
            }
          }
          }
        }
        }
      }
    }
    if (activeJobCount > 0) item(span = StaggeredGridItemSpan.FullLine) {
      ActiveCollectJobsCard(
        activeJobCount = activeJobCount,
        onOpenTasks = onOpenTasks,
      )
    }
    if (collectUrls.isNotEmpty()) {
      item(span = StaggeredGridItemSpan.FullLine) {
        Card { Column(Modifier.padding(16.dp)) {
          Text("分享采集", style = MaterialTheme.typography.titleMedium)
          collectUrls.forEach { url -> Text(if (url == collectSelectedUrl) "✓ $url" else url, modifier = Modifier.fillMaxWidth().clickable { onSelectCollectUrl(url) }.padding(top = 8.dp), maxLines = 1) }
          Button(onClick = onSubmitCollect, enabled = collectSelectedUrl != null && !collectSubmitting, modifier = Modifier.padding(top = 12.dp)) { Text(if (collectSubmitting) "提交中…" else "一键采集") }
          if (collectMessage != null) Text(collectMessage, modifier = Modifier.padding(top = 8.dp))
        } }
      }
    }
    if (state.fromCache) item(span = StaggeredGridItemSpan.FullLine) { Text("当前显示离线缓存，联网后可点刷新获取最新内容。", color = MaterialTheme.colorScheme.onSurfaceVariant) }
    if (shouldShowLibrarySkeleton(state.loading, state.articles, isColdStart = state.view == LibraryView.Inbox && state.searchQuery.isBlank())) {
      items(4) { LibrarySkeletonCard() }
    }
    if (state.error != null) item(span = StaggeredGridItemSpan.FullLine) { ErrorPage(state.error, onRefresh) }
    if (!state.loading && !state.searchPending && state.error == null && state.articles.isEmpty()) item(span = StaggeredGridItemSpan.FullLine) { LibraryEmptyState(view = state.view, isSearchResult = state.searchQuery.isNotBlank(), onAction = onEmptyAction) }
    when (presentationMode) {
      ArticleListPresentationMode.Grid -> staggeredItems(state.articles, key = { it.id }) { article ->
        QiankunjieGridArticleCard(
          article,
          onOpen,
          handleArticleLongPress,
          selectionEnabled = batchMode,
          selected = article.id in selectedArticleIds,
          onSelectionChange = { id -> updateBatch { it.copy(selectedIds = toggleArchiveBatchSelection(it.selectedIds, id)) } },
          modifier = Modifier.fillMaxWidth(),
        )
      }
      ArticleListPresentationMode.Card,
      ArticleListPresentationMode.CompactList -> staggeredItems(state.articles, key = { it.id }) { article ->
        Column {
          when (presentationMode) {
            ArticleListPresentationMode.Card -> QiankunjieArticleCard(
              article,
              onOpen,
              handleArticleLongPress,
              selectionEnabled = batchMode,
              selected = article.id in selectedArticleIds,
              highlighted = activeArticleId == article.id,
              onSelectionChange = { id -> updateBatch { it.copy(selectedIds = toggleArchiveBatchSelection(it.selectedIds, id)) } },
            )
            ArticleListPresentationMode.CompactList -> QiankunjieCompactArticleRow(
              article,
              onOpen,
              handleArticleLongPress,
              selectionEnabled = batchMode,
              selected = article.id in selectedArticleIds,
              highlighted = activeArticleId == article.id,
              onSelectionChange = { id -> updateBatch { it.copy(selectedIds = toggleArchiveBatchSelection(it.selectedIds, id)) } },
            )
            ArticleListPresentationMode.Grid -> Unit
          }
        }
      }
    }
      if (state.articles.isNotEmpty() && !state.fromCache) item(span = StaggeredGridItemSpan.FullLine) {
        Column(modifier = Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
          when {
            state.loadingMore -> InlineLoading("正在加载更多文章…")
            state.loadMoreError != null -> InlineLoadMoreError(message = state.loadMoreError, retry = onLoadMore)
            state.hasMore -> Text("继续上拉加载更多", color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.padding(vertical = 12.dp), style = MaterialTheme.typography.bodySmall)
            else -> Text("你已经看到全部文章了", color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.padding(vertical = 12.dp), style = MaterialTheme.typography.bodySmall)
          }
        }
      }
    }
  }
  }
  if (batchCategoryPickerOpen) CategoryAssignmentSheet(
    title = "批量修改分类",
    subtitle = "搜索或创建分类后应用到所选文章；也可以让 AI 判断。",
    categories = state.archiveCategories,
    recentCategories = state.recentArchiveCategories,
    currentCategoryId = null,
    targetCount = selectedArticleIds.size,
    loading = state.archiveCategoriesLoading,
    loadError = state.archiveCategoriesError,
    onRetry = onRetryCategories,
    onDismissRequest = { updateBatch { it.copy(categoryPickerOpen = false) } },
    onSelectAi = {
      updateBatch { it.copy(categoryPickerOpen = false) }
      onBulkCategoryAi(selectedArticleIds)
    },
    onAssign = { categoryId -> assignSelectedToCategory(categoryId, archiveIfNeeded = false) },
    onCreateCategory = onCreateCategory,
    onAssigned = onAssigned,
  )
  if (batchArchivePickerOpen) CategoryAssignmentSheet(
    title = "批量归档到哪里？",
    subtitle = "分类只用于归档文章；选择后这些文章会移入「归档」，也可以让 AI 判断。",
    categories = state.archiveCategories,
    recentCategories = state.recentArchiveCategories,
    currentCategoryId = null,
    targetCount = selectedArticleIds.size,
    loading = state.archiveCategoriesLoading,
    loadError = state.archiveCategoriesError,
    onRetry = onRetryCategories,
    onDismissRequest = { updateBatch { it.copy(archivePickerOpen = false) } },
    onSelectAi = {
      updateBatch { it.copy(archivePickerOpen = false) }
      onBulkToolbarAction(BulkToolbarAction.Archive, selectedArticleIds)
    },
    onAssign = { categoryId -> assignSelectedToCategory(categoryId, archiveIfNeeded = true) },
    onCreateCategory = onCreateCategory,
    onAssigned = onAssigned,
  )
}

internal fun shouldShowLibraryControls(view: LibraryView, searchQuery: String): Boolean =
  view != LibraryView.Published || searchQuery.isNotBlank()

internal fun detailCategoryActionIcon() = Icons.Outlined.FolderOpen

@Composable
private fun shimmerBrush(): Brush {
  val transition = rememberInfiniteTransition(label = "shimmer")
  val progress by transition.animateFloat(
    initialValue = 0f,
    targetValue = 1f,
    animationSpec = infiniteRepeatable(tween(1500, easing = LinearEasing), RepeatMode.Restart),
    label = "shimmerProgress",
  )
  val palette = shimmerColors(isDark = MaterialTheme.colorScheme.surface.luminance() < 0.5f)
  val base = if (palette.usesDarkSurfaceBase) {
    MaterialTheme.colorScheme.surfaceVariant
  } else {
    MaterialTheme.colorScheme.onSurface.copy(alpha = palette.baseAlpha)
  }
  val highlight = if (palette.usesDarkSurfaceBase) {
    MaterialTheme.colorScheme.outlineVariant
  } else {
    MaterialTheme.colorScheme.onSurface.copy(alpha = palette.highlightAlpha)
  }
  return Brush.linearGradient(
    colors = listOf(base, highlight, base),
    start = Offset(progress * 800 - 400, 0f),
    end = Offset(progress * 800, 0f),
  )
}

@Composable
private fun LibrarySkeletonCard() {
  val brush = shimmerBrush()
  Card(
    modifier = Modifier.fillMaxWidth(),
    colors = androidx.compose.material3.CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
    shape = MaterialTheme.shapes.large,
  ) {
    Column {
      Box(modifier = Modifier.fillMaxWidth().height(156.dp).background(brush))
      Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Box(modifier = Modifier.fillMaxWidth(0.5f).height(14.dp).background(brush, MaterialTheme.shapes.small))
        Box(modifier = Modifier.fillMaxWidth().height(20.dp).background(brush, MaterialTheme.shapes.small))
        Box(modifier = Modifier.fillMaxWidth(0.9f).height(20.dp).background(brush, MaterialTheme.shapes.small))
        Box(modifier = Modifier.fillMaxWidth(0.7f).height(14.dp).background(brush, MaterialTheme.shapes.small))
      }
    }
  }
}

@Composable
private fun ReaderLoadingScreen(sourceViewTitle: String, onBack: () -> Unit) {
  val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  Scaffold(
    containerColor = palette.canvasBackground,
    topBar = {
      QiankunjieReaderTopBar(
        crumb = "$sourceViewTitle / 正在打开…",
        articleActive = true,
        analysisActive = false,
        onBack = onBack,
        onOpenOriginal = {},
        onOpenAnalysis = {},
      )
    },
  ) { padding ->
    ArticleDetailSkeleton(modifier = Modifier.padding(top = padding.calculateTopPadding()))
  }
}

@Composable
internal fun ArticleDetailSkeleton(modifier: Modifier = Modifier) {
  val brush = shimmerBrush()
  Column(
    modifier = modifier.fillMaxSize().background(com.idickies.storing.ui.theme.QiankunjieTheme.palette.canvasBackground).padding(horizontal = 18.dp, vertical = 16.dp),
    verticalArrangement = Arrangement.spacedBy(12.dp),
  ) {
    // 封面图占位（2.35:1，与正文封面一致）
    Box(modifier = Modifier.fillMaxWidth().aspectRatio(2.35f).background(brush, MaterialTheme.shapes.large))
    // 标题
    Box(modifier = Modifier.fillMaxWidth(0.8f).height(24.dp).background(brush, MaterialTheme.shapes.small))
    Box(modifier = Modifier.fillMaxWidth(0.5f).height(24.dp).background(brush, MaterialTheme.shapes.small))
    // Meta
    Box(modifier = Modifier.fillMaxWidth(0.4f).height(14.dp).background(brush, MaterialTheme.shapes.small))
    Spacer(Modifier.height(8.dp))
    // AI 摘要卡片占位
    Box(modifier = Modifier.fillMaxWidth().height(80.dp).background(brush, MaterialTheme.shapes.medium))
    Spacer(Modifier.height(8.dp))
    // 正文
    repeat(8) { i ->
      Box(modifier = Modifier.fillMaxWidth(if (i == 3 || i == 7) 0.7f else 1f).height(14.dp).background(brush, MaterialTheme.shapes.small))
    }
    Spacer(Modifier.height(8.dp))
    // 小标题
    Box(modifier = Modifier.fillMaxWidth(0.6f).height(18.dp).background(brush, MaterialTheme.shapes.small))
    // 更多正文
    repeat(6) { i ->
      Box(modifier = Modifier.fillMaxWidth(if (i == 5) 0.5f else 1f).height(14.dp).background(brush, MaterialTheme.shapes.small))
    }
  }
}

@Composable
private fun ReaderProgressBar(
  progress: () -> Float,
  track: Color,
  start: Color,
  end: Color,
) {
  val brush = remember(start, end) { Brush.horizontalGradient(listOf(start, end)) }
  // 进度只在 draw 阶段读取与绘制，滚动时 0 次 Compose 重组。
  Box(
    modifier = Modifier
      .fillMaxWidth()
      .height(2.dp)
      .background(track)
      .drawBehind {
        val fraction = progress().coerceIn(0f, 1f)
        if (fraction > 0f) {
          drawRect(brush = brush, size = Size(size.width * fraction, size.height))
        }
      },
  )
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun ArticleReader(article: ArticleDetail, sourceViewTitle: String, uiScale: UiScalePreset, canManage: Boolean, themeStyle: AppThemeStyle, showReaderProgress: Boolean, readerColorScheme: ReaderColorScheme, readerPreferences: ReaderPreferences, processingAction: ArticleProcessingAction?, permanentDeleting: Boolean, detailRefreshing: Boolean, detailRefreshVersion: Int, savedReadingPosition: Float?, isOfflineAvailable: Boolean, isReadingOffline: Boolean, isReadingCached: Boolean, downloadingOffline: Boolean, deepAnalysis: DeepAnalysisUiState, startInAnalysisMode: Boolean = false, onAnalysisStarted: () -> Unit = {}, onOpenOfflineAsset: (Uri) -> android.webkit.WebResourceResponse?, onLoadReaderImage: (String, Map<String, String>) -> android.webkit.WebResourceResponse?, onReaderPageFinished: () -> Unit, onBack: () -> Unit, onFavorite: () -> Unit, onArchive: () -> Unit, archiveCategories: List<ArticleCategory>, recentArchiveCategories: List<ArticleCategory>, archiveCategoriesLoading: Boolean, archiveCategoriesError: String?, onRetryArchiveCategories: () -> Unit, onAssignCategory: suspend (ArticleCategory) -> CategoryAssignmentResult, onCreateCategory: suspend (CategoryMutationRequest) -> CategoryCreationResult, onCategoryAssigned: (String) -> Unit, onReclassify: () -> Unit, onPublication: () -> Unit, onOpenSharePoster: () -> Unit, onProcess: (ArticleProcessingAction) -> Unit, onDownloadOffline: () -> Unit, onUpdateOffline: () -> Unit, onDeleteOffline: () -> Unit, onDelete: () -> Unit, onDeletePermanent: () -> Unit, onRefresh: () -> Unit, onUpdateTitle: (String) -> Unit, onSaveReadingPosition: (Float) -> Unit, onDeepAnalysis: () -> Unit, onDismissDeepAnalysis: () -> Unit, onSubmitDeepAnalysis: () -> Unit, onDeleteDeepAnalysis: () -> Unit, onRestoreDeepAnalysis: (Int) -> Unit, onLoadDeepAnalysisOffline: suspend (Int) -> DeepAnalysisReport?) {
  val context = LocalContext.current
  val isDarkAppearance = isQiankunjieDarkTheme()
  val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  val effectiveReaderPreferences = remember(readerPreferences, uiScale) {
    readerPreferences.copy(textZoomPercent = (readerPreferences.textZoomPercent * uiScale.scale).roundToInt())
  }
  val readerDensity = LocalDensity.current
  val readerCollapseController = remember(article.id, readerDensity) {
    com.idickies.storing.ui.components.BottomBarScrollCollapseController(readerDensity.density)
  }
  var readerBottomBarCollapsed by remember(article.id) { mutableStateOf(false) }
  LaunchedEffect(article.id) {
    if (savedReadingPosition != null) readerCollapseController.lock() else readerCollapseController.unlock()
    readerCollapseController.reset()
    readerBottomBarCollapsed = false
  }
  var readerMode by rememberSaveable(article.id) { mutableStateOf(if (startInAnalysisMode) "analysis" else "article") }
  LaunchedEffect(readerMode) {
    readerCollapseController.reset()
    readerBottomBarCollapsed = false
  }
  // 通知深链要求直接进入深度解析时，切到解析页并拉取报告一次。
  LaunchedEffect(article.id, startInAnalysisMode) {
    if (startInAnalysisMode) {
      readerMode = "analysis"
      onAnalysisStarted()
      onDeepAnalysis()
    }
  }
  var currentScrollPercentage by remember(article.id) { mutableStateOf(0f) }
  var confirmDelete by remember { mutableStateOf(false) }
  var confirmPermanentDelete by remember { mutableStateOf(false) }
  var confirmPublication by remember { mutableStateOf<PublicationAction?>(null) }
  var showRenameDialog by remember { mutableStateOf(false) }
  var renameDraft by remember { mutableStateOf("") }
  var confirmProcessing by remember { mutableStateOf<ArticleProcessingAction?>(null) }
  var moreExpanded by remember { mutableStateOf(false) }
  var categoryPickerOpen by remember { mutableStateOf(false) }
  var showCategoryReason by remember { mutableStateOf(false) }
  var showDeepAnalysisFailure by remember(article.id) { mutableStateOf(false) }
  var offlineReport by remember(article.id) { mutableStateOf<DeepAnalysisReport?>(null) }
  var pendingExternalJump by remember(article.id) { mutableStateOf<PendingExternalJump?>(null) }
  LaunchedEffect(article.id, readerMode, deepAnalysis.report) {
    if (readerMode == "analysis") {
      offlineReport = deepAnalysis.report ?: onLoadDeepAnalysisOffline(article.id)
    }
  }
  var confirmDeepAnalysisDelete by remember(article.id) { mutableStateOf(false) }
  var confirmDeepAnalysisRegenerate by remember(article.id) { mutableStateOf(false) }
  val currentDeepAnalysisStatus = deepAnalysis.status ?: article.deepAnalysis?.status
  val hasDeepAnalysisReport = offlineReport != null || deepAnalysis.report != null
  val canDeleteDeepAnalysis = com.idickies.storing.reader.DeepAnalysisPresentation.hasDeletableDeepAnalysis(
    hasReport = hasDeepAnalysisReport,
    status = currentDeepAnalysisStatus,
    offline = isReadingOffline,
  )
  BackHandler(onBack = onBack)
  val publicUrl = article.publicId?.let { "https://storing.idickies.cc/p/$it" }

  fun shareOriginalUrl() {
    article.originalUrl?.let { url ->
      try {
        context.startActivity(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, url))
      } catch (e: android.content.ActivityNotFoundException) {
        android.widget.Toast.makeText(context, "没有可用的分享应用", android.widget.Toast.LENGTH_SHORT).show()
      }
    }
  }

  fun copyPublicUrl() {
    publicUrl?.let { url ->
      val clipboard = context.getSystemService(ClipboardManager::class.java)
      val clip = android.content.ClipData.newUri(context.contentResolver, "公开链接", Uri.parse(url))
      clipboard?.setPrimaryClip(clip)
      android.widget.Toast.makeText(context, "公开链接已复制", android.widget.Toast.LENGTH_SHORT).show()
    }
  }

  fun sharePublicUrl() {
    publicUrl?.let { url ->
      val intent = Intent(Intent.ACTION_SEND).setType("text/plain")
        .putExtra(Intent.EXTRA_TEXT, url)
        .putExtra(Intent.EXTRA_SUBJECT, article.displayTitle)
      try {
        context.startActivity(Intent.createChooser(intent, "分享公开链接"))
      } catch (e: android.content.ActivityNotFoundException) {
        android.widget.Toast.makeText(context, "没有可用的分享应用", android.widget.Toast.LENGTH_SHORT).show()
      }
    }
  }
  Scaffold(
    modifier = Modifier.background(liquidGlassBackdropBrush()),
    containerColor = Color.Transparent,
    contentColor = MaterialTheme.colorScheme.onBackground,
    topBar = {
      QiankunjieReaderTopBar(
        crumb = "${sourceViewTitle} / ${article.displayTitle}",
        articleActive = readerMode == "article",
        analysisActive = readerMode == "analysis",
        deepAnalysisStatus = currentDeepAnalysisStatus,
        onBack = onBack,
        onOpenOriginal = { readerMode = "article" },
        onOpenAnalysis = {
          readerMode = "analysis"
          if (currentDeepAnalysisStatus == "failed") {
            showDeepAnalysisFailure = true
          }
          onDeepAnalysis()
        },
      ) {
          if (canManage && article.isArchived) {
            IconButton(onClick = { categoryPickerOpen = true }, enabled = processingAction == null, modifier = Modifier.size(32.dp)) {
              Icon(detailCategoryActionIcon(), contentDescription = "修改分类", modifier = Modifier.size(18.dp))
            }
          }
          Box {
            IconButton(onClick = { moreExpanded = true }, enabled = processingAction == null, modifier = Modifier.size(32.dp)) {
              Icon(Icons.Outlined.MoreVert, contentDescription = "更多阅读操作", modifier = Modifier.size(18.dp))
            }
            QiankunjieOverflowMenu(
              expanded = moreExpanded,
              onDismissRequest = { moreExpanded = false },
              anchorWidth = 32.dp,
              menuWidth = libraryMenuMetrics.sortMenuWidth,
            ) {
              if (readerMode == "analysis") {
                QiankunjieMenuItem(
                  text = if (hasDeepAnalysisReport) "重新生成深度解析" else "生成深度解析",
                  icon = Icons.Outlined.Sync,
                  onClick = { moreExpanded = false; confirmDeepAnalysisRegenerate = true },
                )
                if (canDeleteDeepAnalysis) QiankunjieMenuDivider()
              }
              QiankunjieMenuItem(
                text = "分享原网页",
                icon = Icons.Outlined.IosShare,
                enabled = isWebOriginalUrl(article.originalUrl),
                onClick = { moreExpanded = false; shareOriginalUrl() },
              )
              if (canManage) QiankunjieMenuItem(
                text = "修改标题",
                icon = Icons.Outlined.Edit,
                onClick = { moreExpanded = false; renameDraft = article.displayTitle; showRenameDialog = true },
              )
              if (article.isPublished && publicUrl != null) QiankunjieMenuItem(
                text = "复制公开链接",
                icon = Icons.Outlined.Link,
                onClick = { moreExpanded = false; copyPublicUrl() },
              )
              if (article.isPublished && publicUrl != null) QiankunjieMenuItem(
                text = "分享公开链接",
                icon = Icons.Outlined.IosShare,
                onClick = { moreExpanded = false; sharePublicUrl() },
              )
              if (article.isPublished && publicUrl != null) QiankunjieMenuItem(
                text = "生成分享海报",
                icon = Icons.Outlined.Image,
                onClick = { moreExpanded = false; onOpenSharePoster() },
              )
              if (canManage) QiankunjieMenuItem(
                text = if (article.isFavorited) "取消收藏" else "收藏",
                icon = if (article.isFavorited) Icons.Filled.Star else Icons.Outlined.StarBorder,
                onClick = { moreExpanded = false; onFavorite() },
              )
              if (canManage) QiankunjieMenuItem(
                text = if (article.isArchived) "移回收件箱" else "归档并分类",
                icon = if (article.isArchived) Icons.Outlined.MoveToInbox else Icons.Outlined.Archive,
                onClick = { moreExpanded = false; onArchive() },
              )
              if (canManage && article.isArchived) QiankunjieMenuItem(
                text = "修改分类",
                icon = detailCategoryActionIcon(),
                onClick = { moreExpanded = false; categoryPickerOpen = true },
              )
              if (canManage && article.categoryResult?.reviewStatus == "needs_review") QiankunjieMenuItem(
                text = "重新判断分类",
                icon = Icons.Outlined.Sync,
                onClick = { moreExpanded = false; onReclassify() },
              )
              if (canManage) QiankunjieMenuItem(
                text = publicationAction(article.isPublished).label,
                icon = Icons.Outlined.Public,
                onClick = { moreExpanded = false; confirmPublication = publicationAction(article.isPublished) },
              )
              if (canManage) {
                QiankunjieMenuDivider()
                ArticleProcessingAction.entries.filter { it != ArticleProcessingAction.ReclassifyCategory }.forEach { action ->
                  QiankunjieMenuItem(
                    text = action.label,
                    icon = if (action == ArticleProcessingAction.Refetch) Icons.Outlined.Replay else Icons.Outlined.Sync,
                    onClick = { moreExpanded = false; confirmProcessing = action },
                  )
                }
              }
              if (canManage && !downloadingOffline) {
                if (isOfflineAvailable) {
                  QiankunjieMenuItem(
                    text = "更新离线保存",
                    icon = Icons.Outlined.Sync,
                    onClick = { moreExpanded = false; onUpdateOffline() },
                  )
                  QiankunjieMenuItem(
                    text = "删除离线保存",
                    icon = Icons.Outlined.CloudOff,
                    onClick = { moreExpanded = false; onDeleteOffline() },
                  )
                } else {
                  QiankunjieMenuItem(
                    text = "离线保存（含图片）",
                    icon = Icons.Outlined.CloudDownload,
                    enabled = !article.contentHtml.isNullOrBlank(),
                    onClick = { moreExpanded = false; onDownloadOffline() },
                  )
                }
              }
              if ((readerMode == "analysis" && canDeleteDeepAnalysis) || canManage) {
                QiankunjieMenuDivider()
                if (readerMode == "analysis" && canDeleteDeepAnalysis) QiankunjieMenuItem(
                  text = "删除深度解析报告",
                  icon = Icons.Outlined.DeleteOutline,
                  danger = true,
                  onClick = { moreExpanded = false; confirmDeepAnalysisDelete = true },
                )
                if (canManage) QiankunjieMenuItem(
                  text = "删除",
                  icon = Icons.Outlined.DeleteOutline,
                  danger = true,
                  onClick = { moreExpanded = false; confirmDelete = true },
                )
                if (canManage) QiankunjieMenuItem(
                  text = "永久删除",
                  icon = Icons.Outlined.DeleteForever,
                  danger = true,
                  onClick = { moreExpanded = false; confirmPermanentDelete = true },
                )
              }
            }
          }
      }
    },
    bottomBar = {
      if (canManage && processingAction == null) ReaderActionBar(
        originalUrl = article.originalUrl,
        isFavorited = article.isFavorited,
        isArchived = article.isArchived,
        shareEnabled = !article.originalUrl.isNullOrBlank(),
        onOpenOriginal = { pendingExternalJump = ExternalJumpPresentation.pending(article.originalUrl, ExternalJumpSource.Original) },
        onFavorite = onFavorite,
        onArchive = onArchive,
        onShare = ::shareOriginalUrl,
        collapsed = readerBottomBarCollapsed,
      )
      if (canManage && processingAction != null) {
        Surface(color = MaterialTheme.colorScheme.surfaceVariant) {
          Row(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 14.dp),
            horizontalArrangement = Arrangement.spacedBy(10.dp),
            verticalAlignment = Alignment.CenterVertically,
          ) {
            CircularProgressIndicator(modifier = Modifier.size(20.dp), strokeWidth = 2.dp)
            Text("正在${processingAction.label}，请稍候…", style = MaterialTheme.typography.bodyMedium)
          }
        }
      }
      if (downloadingOffline) {
        Surface(color = MaterialTheme.colorScheme.surfaceVariant) {
          Row(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 14.dp),
            horizontalArrangement = Arrangement.spacedBy(10.dp),
            verticalAlignment = Alignment.CenterVertically,
          ) {
            CircularProgressIndicator(modifier = Modifier.size(20.dp), strokeWidth = 2.dp)
            Text("正在保存离线内容…", style = MaterialTheme.typography.bodyMedium)
          }
        }
      }
    },
  ) { padding ->
    if (readerMode == "analysis") {
      Column(modifier = Modifier.fillMaxSize().padding(top = padding.calculateTopPadding())) {
      if (showReaderProgress) {
        ReaderProgressBar(
          progress = { currentScrollPercentage },
          track = palette.subtleFill,
          start = palette.accentGold,
          end = palette.accentJade,
        )
      }
      Box(modifier = Modifier.weight(1f)) {
      DeepAnalysisReportContent(
        article = DeepAnalysisArticleContext(
          title = article.displayTitle,
          source = article.source,
          author = article.author,
          publishTime = article.publishTime,
          coverImage = article.coverImage,
        ),
        report = offlineReport,
        record = deepAnalysis.record,
        statusText = when {
          deepAnalysis.loading && deepAnalysis.status == null -> "加载中"
          deepAnalysis.status == "queued" || deepAnalysis.status == "running" -> "解析中"
          deepAnalysis.status == "succeeded" -> "已有报告"
          deepAnalysis.status == "failed" -> "解析失败"
          else -> "未生成"
        },
        offline = isReadingOffline,
        loading = deepAnalysis.loading,
        errorMessage = deepAnalysis.errorMessage ?: deepAnalysis.summary?.errorMessage,
        deleting = deepAnalysis.deleting,
        onDismiss = { readerMode = "article" },
        onGenerate = { confirmDeepAnalysisRegenerate = true },
        onRetry = onSubmitDeepAnalysis,
        onReload = onDeepAnalysis,
        onDelete = { confirmDeepAnalysisDelete = true },
        standalone = false,
        onScrollCollapse = { deltaDown, atTop, atEnd ->
          readerBottomBarCollapsed = readerCollapseController.onScroll(
            deltaDownPx = deltaDown,
            scrollY = if (atTop) 0 else 100,
            scrollPercentage = if (atEnd) 0.99f else 0f,
          )
        },
        contentPadding = PaddingValues(
          start = 20.dp,
          end = 20.dp,
          top = 12.dp,
          bottom = 112.dp + WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding(),
        ),
      )
      }
      }
    } else {
    val html = article.contentHtml
    var webLoaded by remember(article.id, detailRefreshVersion) { mutableStateOf(false) }
    var pendingRestorePosition by remember(article.id, detailRefreshVersion) { mutableStateOf<Float?>(null) }
    var hasRestoredPosition by remember(article.id, detailRefreshVersion) { mutableStateOf(false) }
    // WebView 通铺至屏幕底边，正文可自然滑入悬浮底栏后方；
    // 滚动余量通过 CSS --qj-bottom-pad 注入，末行落在底栏上方 24dp，无硬截断。
    // 始终按展开态底栏预留滚动余量，避免底栏收小/展开时正文重排跳动。
    val expandedBarHeightPx = with(readerDensity) {
      (compactBottomBarMetrics.actionHeight + compactBottomBarMetrics.bottomPadding + 24.dp).roundToPx()
    }
    val navigationBarPx = WindowInsets.navigationBars.getBottom(readerDensity)
    val readerBottomPaddingPx = (expandedBarHeightPx + navigationBarPx)
      .coerceAtLeast(with(readerDensity) { 108.dp.roundToPx() })
    Column(
      modifier = Modifier
        .fillMaxSize()
        .padding(top = padding.calculateTopPadding()),
    ) {
        if (showReaderProgress && !html.isNullOrBlank()) {
          ReaderProgressBar(
            progress = { currentScrollPercentage },
            track = palette.subtleFill,
            start = palette.accentGold,
            end = palette.accentJade,
          )
        }
        if (!html.isNullOrBlank()) {
          val documentBaseUrl = if (isReadingOffline) com.idickies.storing.offline.offlineDocumentBaseUrl(article.id) else "https://storing.idickies.cc"
          key(article.id, detailRefreshVersion) {
            val headerHtml = ReaderDocument.buildArticleHeader(
              article,
              readerColorScheme,
              isOfflineAvailable,
              isReadingCached,
              themeStyle,
            )
            val webViewHolder = remember(article.id, detailRefreshVersion) { mutableStateOf<android.webkit.WebView?>(null) }
            LaunchedEffect(readerColorScheme, effectiveReaderPreferences, themeStyle, readerBottomPaddingPx) {
              if (!webLoaded) return@LaunchedEffect
              val target = webViewHolder.value ?: return@LaunchedEffect
              ReaderWebView.applyAppearance(
                target,
                readerColorScheme,
                effectiveReaderPreferences,
                themeStyle,
                bottomPaddingPx = readerBottomPaddingPx,
              )
            }
            // Fallback: ensure skeleton disappears even if onPageCommitVisible doesn't fire.
            LaunchedEffect(article.id, detailRefreshVersion) {
              kotlinx.coroutines.delay(3000)
              webLoaded = true
            }
            Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
              val refreshColor = MaterialTheme.colorScheme.primary.toArgb()
              val refreshBackground = MaterialTheme.colorScheme.surfaceVariant.toArgb()
              AndroidView(
                factory = { webContext ->
                  val readerWebView = android.webkit.WebView(webContext).apply {
                    webViewHolder.value = this
                    ReaderWebView.configure(
                      this,
                      effectiveReaderPreferences,
                      onOpenExternalUrl = { uri ->
                        pendingExternalJump = ExternalJumpPresentation.pending(uri.toString(), ExternalJumpSource.InlineLink)
                      },
                      onCategoryReasonRequested = { showCategoryReason = true },
                      onDeepAnalysisRequested = {
                        readerMode = "analysis"
                        onDeepAnalysis()
                      },
                      offlineResourceLoader = if (isReadingOffline) onOpenOfflineAsset else null,
                      imageCacheLoader = if (isReadingOffline) null else { request ->
                        onLoadReaderImage(request.url.toString(), request.requestHeaders)
                      },
                      onPageFinished = {
                        val target = pendingRestorePosition
                          ?: savedReadingPosition.takeUnless { hasRestoredPosition }
                        target?.let { pos -> ReaderWebView.restoreScrollPosition(this, pos) }
                        pendingRestorePosition = null
                        hasRestoredPosition = true
                        // 恢复阅读位置完成后解锁底栏收放，避免程序化滚动误触发收小。
                        readerCollapseController.unlock()
                        readerCollapseController.reset()
                        readerBottomBarCollapsed = false
                        onReaderPageFinished()
                      },
                      onPageCommitVisible = { webLoaded = true },
                      onScrollChanged = { percentage -> currentScrollPercentage = percentage },
                      onScrollMetrics = { dy, scrollY, percentage ->
                        readerBottomBarCollapsed = readerCollapseController.onScroll(
                          deltaDownPx = dy.toFloat(),
                          scrollY = scrollY,
                          scrollPercentage = percentage,
                        )
                      },
                    )
                    ReaderWebView.loadCapturedHtml(
                      this,
                      html,
                      readerColorScheme,
                      effectiveReaderPreferences,
                      headerHtml,
                      documentBaseUrl = documentBaseUrl,
                      themeStyle = themeStyle,
                      bottomPaddingPx = readerBottomPaddingPx,
                    )
                  }
                  SwipeRefreshLayout(webContext).apply {
                    // WebView 未持焦点时，第一下滑动会被用于获取焦点而不是滚动；
                    // 让父容器先行持有触摸焦点，避免详情页首次滑动失效。
                    descendantFocusability = ViewGroup.FOCUS_BEFORE_DESCENDANTS
                    isFocusableInTouchMode = true
                    setColorSchemeColors(refreshColor)
                    setProgressBackgroundColorSchemeColor(refreshBackground)
                    setOnRefreshListener(onRefresh)
                    addView(
                      readerWebView,
                      ViewGroup.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT),
                    )
                  }
                },
                update = { swipeRefresh -> swipeRefresh.isRefreshing = detailRefreshing },
                onRelease = { swipeRefresh ->
                  // 彻底退出阅读页或切换文章时销毁 Chromium 原生堆，防止 WebView 泄漏 Activity。
                  swipeRefresh.setOnRefreshListener(null)
                  val webView = (0 until swipeRefresh.childCount)
                    .map { swipeRefresh.getChildAt(it) }
                    .filterIsInstance<android.webkit.WebView>()
                    .firstOrNull()
                  if (webView != null) {
                    webView.stopLoading()
                    webView.webViewClient = android.webkit.WebViewClient()
                    webView.setOnScrollChangeListener(null)
                    webView.loadUrl("about:blank")
                    webView.clearHistory()
                    webView.clearCache(false)
                    swipeRefresh.removeView(webView)
                    webView.destroy()
                  }
                  swipeRefresh.removeAllViews()
                },
                modifier = Modifier.fillMaxSize(),
              )
              if (!webLoaded) {
                Surface(modifier = Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.surface) {
                  ArticleDetailSkeleton()
                }
              }
            }
            androidx.compose.runtime.DisposableEffect(article.id, detailRefreshVersion) {
              onDispose { onSaveReadingPosition(currentScrollPercentage) }
            }
          }
        } else {
          PullToRefreshBox(
            isRefreshing = detailRefreshing,
            onRefresh = onRefresh,
            modifier = Modifier.fillMaxSize(),
          ) {
            LazyColumn(
              modifier = Modifier.fillMaxSize(),
              contentPadding = PaddingValues(
                start = 22.dp,
                end = 22.dp,
                top = 18.dp,
                bottom = padding.calculateBottomPadding() + 24.dp,
              ),
              verticalArrangement = Arrangement.spacedBy(18.dp),
            ) {
            article.coverImage?.trim()?.takeIf { it.startsWith("https://") || it.startsWith("http://") }?.let { coverUrl ->
              item {
                AsyncImage(
                  model = coverUrl,
                  contentDescription = "文章封面",
                  contentScale = ContentScale.Crop,
                  modifier = Modifier
                    .fillMaxWidth()
                    .aspectRatio(2.35f)
                    .clip(RoundedCornerShape(14.dp)),
                )
              }
            }
            item {
              Text(article.source ?: "已保存文章", style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.primary)
              Text(article.displayTitle, style = MaterialTheme.typography.headlineMedium, modifier = Modifier.padding(top = 8.dp))
            }
            article.aiSummary?.takeIf { it.isNotBlank() }?.let { summary ->
              item {
                Card(colors = androidx.compose.material3.CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.primaryContainer)) {
                  Column(Modifier.padding(18.dp)) {
                    Text("AI 摘要", style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.onPrimaryContainer)
                    Text(summary, modifier = Modifier.padding(top = 8.dp), style = MaterialTheme.typography.bodyLarge, color = MaterialTheme.colorScheme.onPrimaryContainer)
                  }
                }
              }
            }
            item {
              Card(colors = androidx.compose.material3.CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceVariant)) {
                Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                  Text("AI 状态", style = MaterialTheme.typography.labelLarge)
                  Text(aiStatusText(article.aiStatus), style = MaterialTheme.typography.bodyMedium)
                  if (article.aiStatus == "failed") {
                    Text(
                      article.aiErrorMessage ?: article.aiErrorCode ?: "生成失败",
                      style = MaterialTheme.typography.bodySmall,
                      color = MaterialTheme.colorScheme.error,
                    )
                    article.aiModel?.let { Text("模型：$it", style = MaterialTheme.typography.bodySmall) }
                    article.aiTotalTokens?.let { Text("用量：$it tokens", style = MaterialTheme.typography.bodySmall) }
                    Button(onClick = { onProcess(ArticleProcessingAction.RegenerateAi) }) { Text("重试") }
                  }
                }
              }
            }
              item { Text(article.contentMd?.takeIf { it.isNotBlank() } ?: "正文暂时不可用", style = MaterialTheme.typography.bodyLarge) }
            }
          }
        }
    }
    }
  }
  if (showCategoryReason) {
    article.categoryResult?.let { categoryResult ->
      CategoryReasonSheet(
        category = article.category,
        categoryResult = categoryResult,
        onDismiss = { showCategoryReason = false },
      )
    }
  }
  if (showDeepAnalysisFailure) {
    QiankunjieAlertDialog(
      onDismissRequest = { showDeepAnalysisFailure = false },
      icon = {
        Icon(
          Icons.Outlined.WarningAmber,
          contentDescription = null,
          tint = MaterialTheme.colorScheme.error,
        )
      },
      title = { Text("深度解析失败") },
      text = {
        Text(
          deepAnalysis.errorMessage
            ?: deepAnalysis.summary?.errorMessage
            ?: article.deepAnalysis?.errorMessage
            ?: "服务端未返回具体原因，可能是网络、AI 配置或任务执行异常。",
          color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
      },
      dismissButton = {
        TextButton(onClick = { showDeepAnalysisFailure = false }) { Text("关闭") }
      },
      confirmButton = {
        TextButton(
          onClick = {
            showDeepAnalysisFailure = false
            onSubmitDeepAnalysis()
          },
        ) { Text("重新生成") }
      },
    )
  }
  if (confirmDeepAnalysisRegenerate) {
    QiankunjieAlertDialog(
      onDismissRequest = { confirmDeepAnalysisRegenerate = false },
      icon = { Icon(Icons.Outlined.AutoAwesome, contentDescription = null, tint = MaterialTheme.colorScheme.primary) },
      title = { Text(if (hasDeepAnalysisReport) "重新生成深度报告？" else "生成深度报告？") },
      text = { Text(if (hasDeepAnalysisReport) "AI 会基于当前正文创建新一版报告。生成完成前仍可阅读当前内容。" else "AI 会基于当前正文生成一份深度报告，完成后可随时查看。") },
      dismissButton = { TextButton(onClick = { confirmDeepAnalysisRegenerate = false }) { Text("取消") } },
      confirmButton = {
        TextButton(
          onClick = {
            confirmDeepAnalysisRegenerate = false
            onSubmitDeepAnalysis()
          },
        ) { Text(if (hasDeepAnalysisReport) "重新生成" else "生成") }
      },
    )
  }
  if (confirmDeepAnalysisDelete) {
    DeepAnalysisDeleteConfirmation(
      deleting = deepAnalysis.deleting,
      onDismiss = { confirmDeepAnalysisDelete = false },
      onConfirm = {
        confirmDeepAnalysisDelete = false
        onDeleteDeepAnalysis()
      },
    )
  }
  confirmProcessing?.let { action ->
    QiankunjieAlertDialog(
      onDismissRequest = { confirmProcessing = null },
      icon = { Icon(if (action == ArticleProcessingAction.Refetch) Icons.Outlined.Replay else Icons.Outlined.Sync, contentDescription = null, tint = MaterialTheme.colorScheme.primary) },
      title = { Text(action.confirmationTitle) },
      text = {
        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
          Text(article.displayTitle, style = MaterialTheme.typography.titleSmall, maxLines = 2, overflow = TextOverflow.Ellipsis)
          Text(action.confirmationMessage, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
      },
      confirmButton = { Button(onClick = { confirmProcessing = null; onProcess(action) }) { Text(action.label) } },
      dismissButton = { TextButton(onClick = { confirmProcessing = null }) { Text("取消") } },
    )
  }
  if (categoryPickerOpen) CategoryAssignmentSheet(
    title = "修改分类",
    subtitle = "搜索并选择分类，或让 AI 根据内容判断。",
    categories = archiveCategories,
    recentCategories = recentArchiveCategories,
    currentCategoryId = article.category?.id,
    loading = archiveCategoriesLoading,
    loadError = archiveCategoriesError,
    onRetry = onRetryArchiveCategories,
    onDismissRequest = { categoryPickerOpen = false },
    onSelectAi = {
      categoryPickerOpen = false
      onReclassify()
    },
    onAssign = { categoryId ->
      val category = archiveCategories.firstOrNull { it.id == categoryId }
      if (category != null) onAssignCategory(category) else CategoryAssignmentResult.Failure("分类已失效，请刷新后重试")
    },
    onCreateCategory = onCreateCategory,
    onAssigned = onCategoryAssigned,
  )
  confirmPublication?.let { action ->
    QiankunjieAlertDialog(
      onDismissRequest = { confirmPublication = null },
      icon = { Icon(Icons.Outlined.Public, contentDescription = null, tint = MaterialTheme.colorScheme.primary) },
      title = { Text(action.confirmationTitle) },
      text = {
        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
          Text(article.displayTitle, style = MaterialTheme.typography.titleSmall, maxLines = 2, overflow = TextOverflow.Ellipsis)
          Text(action.confirmationMessage, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
      },
      confirmButton = { Button(onClick = { confirmPublication = null; onPublication() }) { Text(action.label) } },
      dismissButton = { TextButton(onClick = { confirmPublication = null }) { Text("取消") } },
    )
  }
  if (showRenameDialog) QiankunjieAlertDialog(
    onDismissRequest = { if (processingAction == null) showRenameDialog = false },
    icon = { Icon(Icons.Outlined.Edit, contentDescription = null, tint = MaterialTheme.colorScheme.primary) },
    title = { Text("修改文章标题") },
    text = {
      Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        OutlinedTextField(
          value = renameDraft,
          onValueChange = { renameDraft = it.take(300) },
          label = { Text("标题") },
          minLines = 2,
          maxLines = 4,
          enabled = processingAction == null,
          modifier = Modifier.fillMaxWidth(),
        )
        Text(
          "${renameDraft.trim().length}/300 字，保存后所有设备同步显示。",
          style = MaterialTheme.typography.labelSmall,
          color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
      }
    },
    confirmButton = {
      Button(
        onClick = { val title = renameDraft.trim(); showRenameDialog = false; if (title.isNotEmpty()) onUpdateTitle(title) },
        enabled = processingAction == null && renameDraft.trim().isNotEmpty() && renameDraft.trim() != (article.title ?: ""),
      ) { Text("保存") }
    },
    dismissButton = { TextButton(onClick = { showRenameDialog = false }, enabled = processingAction == null) { Text("取消") } },
  )
  pendingExternalJump?.let { pending ->
    ExternalJumpDialog(
      pending = pending,
      onDismiss = { pendingExternalJump = null },
      onOpen = { url ->
        pendingExternalJump = null
        val uri = runCatching { Uri.parse(url) }.getOrNull()
        if (uri != null) {
          runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, uri)) }
            .onFailure { Toast.makeText(context, "没有可用的浏览器打开此链接", Toast.LENGTH_SHORT).show() }
        }
      },
    )
  }
  if (confirmDelete) QiankunjieAlertDialog(
    onDismissRequest = { confirmDelete = false },
    icon = { Icon(Icons.Outlined.DeleteOutline, contentDescription = null, tint = MaterialTheme.colorScheme.error) },
    title = { Text("从资料库删除？") },
    text = {
      Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Text(article.displayTitle, style = MaterialTheme.typography.titleSmall, maxLines = 2, overflow = TextOverflow.Ellipsis)
        Text("删除后将不再显示在你的资料库中；此操作不会影响原网页。", color = MaterialTheme.colorScheme.onSurfaceVariant)
      }
    },
    confirmButton = { Button(onClick = { confirmDelete = false; onDelete() }, colors = androidx.compose.material3.ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.error, contentColor = MaterialTheme.colorScheme.onError)) { Text("确认删除") } },
    dismissButton = { TextButton(onClick = { confirmDelete = false }) { Text("保留文章") } },
  )
  if (confirmPermanentDelete) QiankunjieAlertDialog(
    onDismissRequest = { if (!permanentDeleting) confirmPermanentDelete = false },
    icon = { Icon(Icons.Outlined.DeleteForever, contentDescription = null, tint = MaterialTheme.colorScheme.error) },
    title = { Text("永久删除这篇文章？") },
    text = {
      Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Text(article.displayTitle, style = MaterialTheme.typography.titleSmall, maxLines = 2, overflow = TextOverflow.Ellipsis)
        Text("永久删除会彻底清除文章正文和元数据，无法恢复。", color = MaterialTheme.colorScheme.error)
        Text("普通删除只是从你的资料库移除，服务器上的原始文章仍会保留。", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
      }
    },
    confirmButton = { Button(onClick = { onDeletePermanent() }, enabled = !permanentDeleting, colors = androidx.compose.material3.ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.error, contentColor = MaterialTheme.colorScheme.onError)) { Text(if (permanentDeleting) "正在删除…" else "永久删除") } },
    dismissButton = { TextButton(onClick = { confirmPermanentDelete = false }, enabled = !permanentDeleting) { Text("取消") } },
  )
}

@Composable
internal fun DeleteProgressBar(progress: DeleteProgressState, modifier: Modifier = Modifier) {
  val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  val animated by animateFloatAsState(
    targetValue = progress.progress.coerceIn(0f, 1f),
    animationSpec = tween(durationMillis = 320),
    label = "deleteProgress",
  )
  Surface(
    color = palette.elevatedSurface,
    contentColor = palette.inkPrimary,
    shape = RoundedCornerShape(12.dp),
    border = androidx.compose.foundation.BorderStroke(1.dp, palette.accentBorder),
    shadowElevation = 6.dp,
    modifier = modifier.fillMaxWidth(),
  ) {
    Row(
      modifier = Modifier.padding(horizontal = 12.dp, vertical = 10.dp),
      horizontalArrangement = Arrangement.spacedBy(10.dp),
      verticalAlignment = Alignment.CenterVertically,
    ) {
      Icon(
        if (progress.finished) Icons.Outlined.CheckCircle else Icons.Outlined.DeleteOutline,
        contentDescription = null,
        tint = if (progress.isPermanent) MaterialTheme.colorScheme.error else palette.accentText,
        modifier = Modifier.size(18.dp),
      )
      Column(modifier = Modifier.weight(1f)) {
        Text(
          progress.message,
          fontSize = 12.sp,
          fontWeight = androidx.compose.ui.text.font.FontWeight.Medium,
          color = palette.inkSecondary,
        )
        androidx.compose.material3.LinearProgressIndicator(
          progress = { animated },
          color = if (progress.isPermanent) MaterialTheme.colorScheme.error else palette.accentGold,
          trackColor = palette.subtleFill,
          modifier = Modifier
            .fillMaxWidth()
            .padding(top = 6.dp)
            .height(3.dp)
            .clip(RoundedCornerShape(2.dp)),
        )
      }
    }
  }
}

/** V1 阅读器顶栏：46dp 画布底 + 返回 / 面包屑 / 原文·解析分段 + 紧凑操作。 */
@Composable
internal fun QiankunjieReaderTopBar(
  crumb: String,
  articleActive: Boolean,
  analysisActive: Boolean,
  deepAnalysisStatus: String? = null,
  onBack: () -> Unit,
  onOpenOriginal: () -> Unit,
  onOpenAnalysis: () -> Unit,
  actions: @Composable RowScope.() -> Unit = {},
) {
  val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  Surface(color = palette.canvasBackground) {
    Column(modifier = Modifier.windowInsetsPadding(WindowInsets.statusBars)) {
      Row(
        modifier = Modifier
          .fillMaxWidth()
          .height(46.dp)
          .padding(start = 4.dp, end = 12.dp),
        horizontalArrangement = Arrangement.spacedBy(4.dp),
        verticalAlignment = Alignment.CenterVertically,
      ) {
        IconButton(onClick = onBack, modifier = Modifier.size(32.dp)) {
          Icon(
            Icons.AutoMirrored.Outlined.ArrowBack,
            contentDescription = "返回资料库",
            tint = palette.inkSecondary,
            modifier = Modifier.size(18.dp),
          )
        }
        Text(
          crumb,
          fontSize = 11.5.sp,
          color = palette.inkMuted,
          maxLines = 1,
          overflow = TextOverflow.Ellipsis,
          modifier = Modifier.weight(1f),
        )
        ReaderModeSwitch(
          articleActive = articleActive,
          analysisActive = analysisActive,
          deepAnalysisStatus = deepAnalysisStatus,
          onOpenOriginal = onOpenOriginal,
          onOpenAnalysis = onOpenAnalysis,
        )
        actions()
      }
      HorizontalDivider(color = palette.hairline, thickness = 0.8.dp)
    }
  }
}

@Composable
private fun ReaderModeSwitch(
  articleActive: Boolean,
  analysisActive: Boolean,
  deepAnalysisStatus: String?,
  onOpenOriginal: () -> Unit,
  onOpenAnalysis: () -> Unit,
) {
  val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  val analysisGenerating = deepAnalysisStatus == "queued" || deepAnalysisStatus == "running"
  val analysisFailed = deepAnalysisStatus == "failed"
  Surface(
    color = palette.subtleFill,
    shape = RoundedCornerShape(8.dp),
    border = androidx.compose.foundation.BorderStroke(0.8.dp, palette.hairline),
  ) {
    Row(
      modifier = Modifier.padding(2.dp),
      horizontalArrangement = Arrangement.spacedBy(2.dp),
      verticalAlignment = Alignment.CenterVertically,
    ) {
      ReaderModeChip(
        label = "原文",
        active = articleActive,
        enabled = true,
        onClick = onOpenOriginal,
      )
      ReaderModeChip(
        label = "✦ 解析",
        active = analysisActive,
        accentActive = true,
        enabled = true,
        generating = analysisGenerating,
        failed = analysisFailed,
        onClick = onOpenAnalysis,
      )
    }
  }
}

@Composable
private fun ReaderModeChip(
  label: String,
  active: Boolean,
  enabled: Boolean,
  accentActive: Boolean = false,
  generating: Boolean = false,
  failed: Boolean = false,
  onClick: () -> Unit,
) {
  val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  val color = when {
    !enabled -> palette.inkMuted.copy(alpha = 0.38f)
    failed -> palette.errorText
    generating -> palette.accentText
    active && accentActive -> palette.accentText
    active -> palette.inkPrimary
    else -> palette.inkMuted
  }
  val background = when {
    !active -> Color.Transparent
    accentActive -> palette.accentSoftPill
    else -> palette.elevatedSurface
  }
  Box(
    modifier = Modifier
      .clip(RoundedCornerShape(6.dp))
      .background(background)
      .clickable(enabled = enabled, onClick = onClick)
      .padding(horizontal = 7.dp, vertical = 3.dp),
  ) {
    Row(
      horizontalArrangement = Arrangement.spacedBy(4.dp),
      verticalAlignment = Alignment.CenterVertically,
    ) {
      if (generating) {
        CircularProgressIndicator(modifier = Modifier.size(10.dp), strokeWidth = 1.5.dp, color = color)
      }
      Text(label, fontSize = 11.sp, fontWeight = if (active) FontWeight.SemiBold else FontWeight.Medium, color = color, maxLines = 1)
    }
  }
}

@Composable
internal fun LibraryEmptyState(view: LibraryView, isSearchResult: Boolean, onAction: (() -> Unit)? = null) {
  val (_, title, message) = if (isSearchResult) {
    Triple(Icons.Outlined.ErrorOutline, "没有匹配的文章", "试试更短的关键词，或切换到其他资料库。")
  } else when (view) {
    LibraryView.Inbox -> Triple(Icons.Outlined.Inbox, "收件箱还是空的", "从浏览器、微信或其他应用分享网页到乾坤戒，内容会出现在这里。")
    LibraryView.Favorites -> Triple(Icons.Outlined.StarBorder, "还没有收藏", "在阅读器中点按收藏图标，就能把文章留在这里。")
    LibraryView.Archive -> Triple(Icons.Outlined.Inventory2, "归档资料库为空", "归档后的文章会被整理到这里，并可按分类浏览；随时可以移回收件箱。")
    LibraryView.Published -> Triple(Icons.Outlined.Public, "暂时还没有公开文章", "发布后的文章会出现在这里，任何人都可以阅读。")
  }
  Column(
    modifier = Modifier.fillMaxWidth().padding(vertical = 44.dp, horizontal = 24.dp),
    horizontalAlignment = Alignment.CenterHorizontally,
    verticalArrangement = Arrangement.spacedBy(10.dp),
  ) {
    val darkTheme = isQiankunjieDarkTheme()
    val emptyGlowPalette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
    Box(
      modifier = Modifier.fillMaxWidth(0.6f).aspectRatio(1f),
      contentAlignment = Alignment.Center,
    ) {
      // 极轻淡同心双环微光，衬在空态水墨图背后，不抢墨线。
      Box(modifier = Modifier.fillMaxSize().border(0.8.dp, emptyGlowPalette.hairline, CircleShape))
      Box(modifier = Modifier.fillMaxSize(0.82f).border(0.8.dp, emptyGlowPalette.hairline, CircleShape))
      Image(
        painter = painterResource(if (darkTheme) R.drawable.empty_library_dark else R.drawable.empty_library_light),
        contentDescription = null,
        modifier = Modifier.fillMaxSize(0.9f),
      )
    }
    Text(title, style = MaterialTheme.typography.titleMedium, fontSize = 15.5.sp, color = MaterialTheme.colorScheme.onBackground)
    if (!isSearchResult) {
      val poetic = when (view) {
        LibraryView.Inbox -> "今日已清 · 案头朗然"
        LibraryView.Favorites -> "值得再读的内容，会一直留在这里"
        LibraryView.Archive -> "纳须弥于芥子，藏万卷于一戒"
        LibraryView.Published -> "把值得的内容留在手边"
      }
      Text(
        poetic,
        fontSize = 12.5.sp,
        lineHeight = 17.sp,
        fontWeight = FontWeight.SemiBold,
        color = com.idickies.storing.ui.theme.QiankunjieTheme.palette.accentText,
        textAlign = TextAlign.Center,
      )
    }
    Text(
      message,
      color = MaterialTheme.colorScheme.onSurfaceVariant,
      fontSize = 12.5.sp,
      lineHeight = 18.sp,
      textAlign = TextAlign.Center,
      modifier = Modifier.fillMaxWidth(),
    )
    if (!isSearchResult && onAction != null) {
      val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
      Button(
        onClick = onAction,
        shape = RoundedCornerShape(com.idickies.storing.ui.theme.QiankunjieRadius.Control),
        colors = androidx.compose.material3.ButtonDefaults.buttonColors(
          containerColor = palette.accentGold,
          contentColor = palette.onAccentGold,
        ),
        contentPadding = PaddingValues(horizontal = 16.dp, vertical = 8.dp),
      ) {
        Text(
          if (view == LibraryView.Inbox) "+ 收纳入戒" else "去收件箱看看",
          fontSize = 12.5.sp,
          fontWeight = FontWeight.SemiBold,
        )
      }
    }
  }
}

@Composable
private fun InlineLoading(message: String) = Row(
  modifier = Modifier.padding(vertical = 16.dp),
  horizontalArrangement = Arrangement.spacedBy(10.dp),
  verticalAlignment = Alignment.CenterVertically,
) {
  CircularProgressIndicator(Modifier.size(18.dp), strokeWidth = 2.dp)
  Text(message, color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodySmall)
}

@Composable
private fun InlineLoadMoreError(message: String, retry: () -> Unit) = Column(
  horizontalAlignment = Alignment.CenterHorizontally,
  verticalArrangement = Arrangement.spacedBy(6.dp),
) {
  Text(message, color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodySmall)
  TextButton(onClick = retry) { Icon(Icons.Outlined.Replay, contentDescription = null, modifier = Modifier.size(18.dp)); Spacer(Modifier.size(6.dp)); Text("重试加载更多") }
}

@Composable
private fun ErrorPage(message: String, retry: () -> Unit) = Surface(
  modifier = Modifier.fillMaxWidth().padding(vertical = 28.dp, horizontal = 4.dp),
  color = MaterialTheme.colorScheme.errorContainer,
  shape = MaterialTheme.shapes.large,
) {
  Column(
    modifier = Modifier.padding(22.dp),
    horizontalAlignment = Alignment.CenterHorizontally,
    verticalArrangement = Arrangement.spacedBy(10.dp),
  ) {
    Icon(Icons.Outlined.ErrorOutline, contentDescription = null, tint = MaterialTheme.colorScheme.error, modifier = Modifier.size(34.dp))
    Text("暂时无法加载", style = MaterialTheme.typography.titleMedium, color = MaterialTheme.colorScheme.onErrorContainer)
    Text(message, color = MaterialTheme.colorScheme.onErrorContainer, style = MaterialTheme.typography.bodyMedium)
    Button(onClick = retry) { Icon(Icons.Outlined.Replay, contentDescription = null, modifier = Modifier.size(18.dp)); Spacer(Modifier.size(6.dp)); Text("重新尝试") }
  }
}
