package com.idickies.storing.uilab

import com.idickies.storing.ui.theme.isQiankunjieDarkTheme

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.OpenInNew
import androidx.compose.material.icons.automirrored.outlined.Label
import androidx.compose.material.icons.outlined.Add
import androidx.compose.material.icons.outlined.Inbox
import androidx.compose.material.icons.outlined.AddLink
import androidx.compose.material.icons.outlined.Close
import androidx.compose.material.icons.outlined.Archive
import androidx.compose.material.icons.outlined.ArrowDownward
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material.icons.outlined.ErrorOutline
import androidx.compose.material.icons.outlined.AutoStories
import androidx.compose.material.icons.outlined.FavoriteBorder
import androidx.compose.material.icons.outlined.StarBorder
import androidx.compose.material.icons.outlined.Public
import androidx.compose.material.icons.outlined.FilterList
import androidx.compose.material.icons.outlined.IosShare
import androidx.compose.material.icons.outlined.Link
import androidx.compose.material.icons.outlined.DeleteForever
import androidx.compose.material.icons.outlined.DeleteOutline
import androidx.compose.material.icons.outlined.Edit
import androidx.compose.material.icons.outlined.MoreVert
import com.idickies.storing.ui.components.QiankunjieMenuDivider
import com.idickies.storing.ui.components.QiankunjieMenuItem
import com.idickies.storing.ui.components.QiankunjieOverflowMenu
import androidx.compose.material.icons.outlined.Replay
import androidx.compose.material.icons.outlined.Sync
import androidx.compose.material.icons.outlined.Search
import androidx.compose.material.icons.automirrored.outlined.Sort
import androidx.compose.material.icons.automirrored.outlined.ViewList
import androidx.compose.material.icons.outlined.ViewAgenda
import androidx.compose.material.icons.outlined.TaskAlt
import androidx.compose.material3.AssistChip
import androidx.compose.material3.AssistChipDefaults
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.viewinterop.AndroidView
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlin.math.roundToInt
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import com.idickies.storing.ui.components.ActiveCollectJobsCard
import com.idickies.storing.ui.components.ReaderActionBar
import com.idickies.storing.reader.ReaderWebView
import com.idickies.storing.ui.QiankunjieSettingsScreen
import com.idickies.storing.ui.CategoryAssignmentSheet
import com.idickies.storing.ui.CategoryManagementContent
import com.idickies.storing.categories.CategoryCreationResult
import com.idickies.storing.categories.CategoryManagementUiState
import com.idickies.storing.library.CategoryAssignmentResult
import com.idickies.storing.library.CategoryMutationRequest
import com.idickies.storing.ui.LoginScreen
import com.idickies.storing.ui.SharePosterScreen
import com.idickies.storing.ui.ArticleDetailSkeleton
import com.idickies.storing.ui.LibraryMoreMenu
import com.idickies.storing.ui.libraryControlMetrics
import com.idickies.storing.ui.libraryArchiveControlMetrics
import com.idickies.storing.ui.LibrarySortMenu
import com.idickies.storing.ui.LibraryEmptyState
import com.idickies.storing.ui.LibraryCatChip
import com.idickies.storing.ui.LibraryToolChip
import com.idickies.storing.ui.LibraryTopBarIcon
import com.idickies.storing.ui.CollectJobsSheetContent
import com.idickies.storing.ui.components.AndroidBulkActionBar
import com.idickies.storing.ShareReceiverSheetBackdropAndPanel
import com.idickies.storing.ShareReceiverSheetState
import com.idickies.storing.collect.CollectJobsUiState
import com.idickies.storing.collect.SharedImportFile
import java.io.File
import com.idickies.storing.ui.LibrarySearchScreen
import com.idickies.storing.ui.theme.ThemeMode
import com.idickies.storing.library.ArchiveSourceFilter
import com.idickies.storing.library.ArticleListPresentationMode
import com.idickies.storing.library.LibrarySort
import com.idickies.storing.library.LibraryView
import com.idickies.storing.library.LibraryUiState
import com.idickies.storing.ui.components.liquidGlassSurfaceColor
import com.idickies.storing.ui.components.liquidGlassBackdropBrush
import com.idickies.storing.ui.components.liquidGlass
import com.idickies.storing.ui.components.LiquidGlassRole
import com.idickies.storing.ui.components.QiankunjieArticleCard
import com.idickies.storing.ui.components.QiankunjieGridArticleCard
import com.idickies.storing.ui.components.QiankunjieCompactArticleRow
import com.idickies.storing.ui.components.QiankunjieCompactBottomBar
import com.idickies.storing.ui.components.CompactBottomBarItem

@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun UiLabScreen(
  initialScenario: UiLabScenario,
  onClose: () -> Unit,
  captureMode: Boolean = false,
  initialMenuExpanded: Boolean = false,
) {
  var scenarioRoute by rememberSaveable { mutableStateOf(initialScenario.route) }
  var previewMoreExpanded by rememberSaveable { mutableStateOf(initialMenuExpanded) }
  var previewPresentationMode by remember { mutableStateOf(ArticleListPresentationMode.CompactList) }
  val scenario = UiLabScenario.fromRoute(scenarioRoute)
  if (scenario == UiLabScenario.Search) {
    LibrarySearchScreen(
      initialQuery = "",
      state = LibraryUiState(articles = UiLabFixtures.library, loading = false),
      onBack = { scenarioRoute = UiLabScenario.Library.route },
      onSearch = {},
      onOpen = {},
      onLongPress = {},
    )
    return
  }
  if (scenario == UiLabScenario.DeepAnalysis) {
    Scaffold(
      containerColor = MaterialTheme.colorScheme.background,
      topBar = {
        com.idickies.storing.ui.QiankunjieReaderTopBar(
          crumb = "收件箱 / ${UiLabFixtures.deepAnalysisArticle.displayTitle}",
          articleActive = false,
          analysisActive = true,
          deepAnalysisStatus = "succeeded",
          onBack = { scenarioRoute = UiLabScenario.Library.route },
          onOpenOriginal = {},
          onOpenAnalysis = {},
          actions = {
            UiLabReaderOverflowActions(analysisMode = true, initiallyExpanded = initialMenuExpanded)
          },
        )
      },
      bottomBar = {
        ReaderActionBar(
          originalUrl = UiLabFixtures.deepAnalysisArticle.originalUrl,
          isFavorited = false,
          isArchived = false,
          shareEnabled = true,
          onOpenOriginal = {},
          onFavorite = {},
          onArchive = {},
          onShare = {},
        )
      },
    ) { padding ->
      Column(modifier = Modifier.fillMaxSize().padding(padding)) {
        val progressPalette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
        Box(modifier = Modifier.fillMaxWidth().height(2.dp).background(progressPalette.hairline)) {
          Box(
            modifier = Modifier
              .fillMaxWidth(0.42f)
              .height(2.dp)
              .background(androidx.compose.ui.graphics.Brush.horizontalGradient(listOf(progressPalette.accentGold, progressPalette.accentJade))),
          )
        }
        Box(modifier = Modifier.weight(1f)) {
        com.idickies.storing.ui.DeepAnalysisReportContent(
          article = com.idickies.storing.ui.DeepAnalysisArticleContext(
            title = UiLabFixtures.deepAnalysisArticle.title ?: "",
            source = UiLabFixtures.deepAnalysisArticle.source,
            author = UiLabFixtures.deepAnalysisArticle.author,
            publishTime = UiLabFixtures.deepAnalysisArticle.publishTime,
            coverImage = null,
          ),
          report = UiLabFixtures.deepAnalysisReport,
          record = UiLabFixtures.deepAnalysisRecord,
          statusText = "已有报告",
          offline = false,
          loading = false,
          errorMessage = null,
          deleting = false,
          onDismiss = { scenarioRoute = UiLabScenario.Library.route },
          onGenerate = {},
          onRetry = {},
          onReload = {},
          onDelete = {},
          standalone = false,
          contentPadding = PaddingValues(start = 20.dp, end = 20.dp, top = 12.dp, bottom = 112.dp),
        )
        }
      }
    }
    return
  }
  if (scenario == UiLabScenario.Poster) {
    SharePosterScreen(
      article = UiLabFixtures.posterArticle,
      publicUrl = "https://storing.idickies.cc/p/240",
      onBack = onClose,
    )
    return
  }
  if (scenario == UiLabScenario.Categories) {
    CategoryManagementContent(
      state = CategoryManagementUiState(
        categories = UiLabFixtures.categories,
        counts = UiLabFixtures.categoryCounts,
        loading = false,
      ),
      onBack = { scenarioRoute = UiLabScenario.Library.route },
      onRefresh = {},
      onCreate = { _, done -> done(true) },
      onUpdate = { _, _, done -> done(true) },
      onToggleActive = {},
      onDelete = { _, _, done -> done(true) },
      onReorder = {},
      onMerge = { _, _, done -> done(true) },
      onOptimize = { _, done -> done(null) },
      onNoticeShown = {},
    )
    return
  }
  if (scenario == UiLabScenario.CategoryManagementError) {
    CategoryManagementContent(
      state = CategoryManagementUiState(
        categories = UiLabFixtures.categories,
        counts = UiLabFixtures.categoryCounts,
        loading = false,
        error = "分类合并失败：网络连接已中断，请重试。",
      ),
      onBack = { scenarioRoute = UiLabScenario.Library.route },
      onRefresh = {},
      onCreate = { _, done -> done(false) },
      onUpdate = { _, _, done -> done(false) },
      onToggleActive = {},
      onDelete = { _, _, done -> done(false) },
      onReorder = {},
      onMerge = { _, _, done -> done(false) },
      onOptimize = { _, done -> done(null) },
      onNoticeShown = {},
    )
    return
  }
  if (scenario == UiLabScenario.CategoryPicker) {
    CategoryAssignmentSheet(
      title = "批量归档到哪里？",
      subtitle = "选择现有分类，或输入名称创建并分类；也可以让 AI 判断。",
      categories = UiLabFixtures.categories,
      recentCategories = listOf(UiLabFixtures.categories[2], UiLabFixtures.categories[1]),
      currentCategoryId = null,
      targetCount = 3,
      onDismissRequest = { scenarioRoute = UiLabScenario.Library.route },
      onSelectAi = {},
      onAssign = { categoryId ->
        val category = UiLabFixtures.categories.first { it.id == categoryId }
        CategoryAssignmentResult.CompletedWithSkipped(category, succeededIds = setOf(1, 2), skippedIds = setOf(3))
      },
      onCreateCategory = { request: CategoryMutationRequest ->
        CategoryCreationResult.Failed("UI Lab 固定失败态：${request.name}")
      },
      onAssigned = {},
    )
    return
  }
  if (scenario.route.startsWith("r5-")) {
    UiLabV362Showcase(scenario)
    return
  }
  if (captureMode) {
    when (scenario) {
      UiLabScenario.Library -> Box(modifier = Modifier.fillMaxSize()) {
        UiLabLibrary(
          previewPresentationMode,
          onPresentationModeChange = { previewPresentationMode = it },
          initialMenuExpanded = initialMenuExpanded,
          itemRepeat = 4,
        )
        Box(modifier = Modifier.align(Alignment.BottomCenter)) { UiLabLibraryDock() }
      }
      UiLabScenario.LibraryCard -> Box(modifier = Modifier.fillMaxSize()) {
        UiLabLibrary(
          ArticleListPresentationMode.Card,
          onPresentationModeChange = {},
          initialMenuExpanded = initialMenuExpanded,
          itemRepeat = 4,
        )
        Box(modifier = Modifier.align(Alignment.BottomCenter)) { UiLabLibraryDock() }
      }
      UiLabScenario.Reader -> UiLabReader(initialMenuExpanded)
      UiLabScenario.Archive -> UiLabArchive(initialMenuExpanded)
      UiLabScenario.Settings -> UiLabSettings()
      UiLabScenario.Collect -> UiLabCollect()
      UiLabScenario.Login -> LoginScreen(submitting = false, errorMessage = null, onLogin = {})
      UiLabScenario.Empty -> UiLabEmptyLibrary()
      UiLabScenario.Tasks -> UiLabTasks()
      UiLabScenario.States -> UiLabStates()
      UiLabScenario.Share -> UiLabShare(captureMode)
      else -> UiLabLibrary(
        previewPresentationMode,
        onPresentationModeChange = { previewPresentationMode = it },
        initialMenuExpanded = initialMenuExpanded,
      )
    }
    return
  }
  val isDarkAppearance = isQiankunjieDarkTheme()
  Scaffold(
    modifier = Modifier.background(liquidGlassBackdropBrush()),
    containerColor = Color.Transparent,
    contentColor = MaterialTheme.colorScheme.onBackground,
    bottomBar = {
      if (scenario == UiLabScenario.Library) {
        UiLabLibraryDock()
      }
    },
    topBar = {
      TopAppBar(
        colors = TopAppBarDefaults.topAppBarColors(containerColor = liquidGlassSurfaceColor()),
        title = {
          Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            androidx.compose.foundation.Image(
              painter = androidx.compose.ui.res.painterResource(com.idickies.storing.R.drawable.brand_logo),
              contentDescription = "乾坤戒品牌标志",
              modifier = Modifier.size(24.dp),
            )
            Text("乾坤戒 UI Lab")
          }
        },
        navigationIcon = { IconButton(onClick = onClose) { Icon(Icons.Outlined.Close, contentDescription = "关闭 UI Lab") } },
        actions = {
          if (scenario == UiLabScenario.Library) {
            IconButton(onClick = {}) { Icon(Icons.Outlined.Add, contentDescription = "采集") }
            IconButton(onClick = { scenarioRoute = UiLabScenario.Search.route }) { Icon(Icons.Outlined.Search, contentDescription = "搜索") }
            Box {
              IconButton(onClick = { previewMoreExpanded = true }) { Icon(Icons.Outlined.MoreVert, contentDescription = "更多") }
              LibraryMoreMenu(
                expanded = previewMoreExpanded,
                onDismissRequest = { previewMoreExpanded = false },
                anchorWidth = 48.dp,
                activeJobCount = 2,
                onOpenTasks = {},
                onOpenSettings = {},
                onCheckUpdate = {},
                onOpenAbout = {},
              )
            }
          } else {
            Text(scenario.route, style = MaterialTheme.typography.labelMedium, modifier = Modifier.padding(end = 16.dp))
          }
        },
      )
    },
  ) { padding ->
    Column(modifier = Modifier.fillMaxSize().padding(padding)) {
      Row(
        modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(horizontal = 16.dp, vertical = 8.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
      ) {
        UiLabScenario.entries.forEach { candidate ->
          FilterChip(
            selected = scenario == candidate,
            onClick = { scenarioRoute = candidate.route },
            label = { Text(candidate.title) },
          )
        }
      }
      when (scenario) {
        UiLabScenario.Login -> LoginScreen(submitting = false, errorMessage = null, onLogin = {})
        UiLabScenario.Library -> UiLabLibrary(previewPresentationMode, onPresentationModeChange = { previewPresentationMode = it })
        UiLabScenario.LibraryCard -> UiLabLibrary(ArticleListPresentationMode.Card, onPresentationModeChange = {})
        UiLabScenario.Archive -> UiLabArchive(initialMenuExpanded)
        UiLabScenario.Search -> Unit
        UiLabScenario.Empty -> UiLabEmptyLibrary()
        UiLabScenario.Reader -> UiLabReader(initialMenuExpanded)
        UiLabScenario.DeepAnalysis -> Unit
        UiLabScenario.Collect -> UiLabCollect()
        UiLabScenario.Poster -> Unit
        UiLabScenario.Share -> UiLabShare(captureMode)
        UiLabScenario.Tasks -> UiLabTasks()
        UiLabScenario.States -> UiLabStates()
        UiLabScenario.Settings -> UiLabSettings()
        UiLabScenario.Categories,
        UiLabScenario.CategoryPicker,
        UiLabScenario.CategoryManagementError -> Unit
        UiLabScenario.R5Update,
        UiLabScenario.R5BulkTop,
        UiLabScenario.R5BulkScrolled,
        UiLabScenario.R5Favorite,
        UiLabScenario.R5DeleteProgress,
        UiLabScenario.R5BottomBar,
        UiLabScenario.R5ExternalJump -> Unit
      }
    }
  }
}

@Composable
private fun UiLabLibraryDock() {
  val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  QiankunjieCompactBottomBar(
    trailing = {
      Box(
        modifier = Modifier
          .size(48.dp)
          .clip(RoundedCornerShape(18.dp))
          .background(palette.accentGold)
          .border(1.dp, palette.accentBorder, RoundedCornerShape(18.dp)),
        contentAlignment = Alignment.Center,
      ) {
        IconButton(onClick = {}) {
          Icon(Icons.Outlined.Add, contentDescription = "采集", tint = palette.onAccentGold, modifier = Modifier.size(22.dp))
        }
      }
    },
  ) {
    CompactBottomBarItem(label = "收件箱", icon = Icons.Outlined.Inbox, selected = true, badgeCount = 2, modifier = androidx.compose.ui.Modifier.weight(1f), onClick = {})
    CompactBottomBarItem(label = "收藏", icon = Icons.Outlined.StarBorder, selected = false, modifier = androidx.compose.ui.Modifier.weight(1f), onClick = {})
    CompactBottomBarItem(label = "归档", icon = Icons.Outlined.Archive, selected = false, modifier = androidx.compose.ui.Modifier.weight(1f), onClick = {})
    CompactBottomBarItem(label = "发布", icon = Icons.Outlined.Public, selected = false, modifier = androidx.compose.ui.Modifier.weight(1f), onClick = {})
  }
}

@Composable
private fun UiLabLibrary(
  presentationMode: ArticleListPresentationMode,
  onPresentationModeChange: (ArticleListPresentationMode) -> Unit,
  initialMenuExpanded: Boolean = false,
  // 截图验收资料库时重复夹具，让列表足够长、内容能真正滚到悬浮底栏后方。
  itemRepeat: Int = 1,
) {
  val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  val articles = remember(itemRepeat) { List(itemRepeat) { UiLabFixtures.library }.flatten() }
  var menuExpanded by remember { mutableStateOf(initialMenuExpanded) }
  Column(modifier = Modifier.fillMaxSize().background(palette.listBackground)) {
    // V1 资料库顶栏：原版 Logo + 视图名 + 篇数 + 布局/搜索/金色采集
    Column(modifier = Modifier.fillMaxWidth().background(palette.canvasBackground).windowInsetsPadding(WindowInsets.statusBars)) {
    Row(
      modifier = Modifier
        .fillMaxWidth()
        .height(46.dp)
        .padding(start = 14.dp, end = 8.dp),
      verticalAlignment = Alignment.CenterVertically,
      horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
      androidx.compose.foundation.Image(
        painter = androidx.compose.ui.res.painterResource(com.idickies.storing.R.drawable.brand_logo),
        contentDescription = "乾坤戒品牌标志",
        modifier = Modifier.size(24.dp),
      )
      Text("收件箱", style = MaterialTheme.typography.titleMedium, fontWeight = androidx.compose.ui.text.font.FontWeight.Bold, color = palette.inkPrimary)
      Text("318 篇", fontSize = 11.5.sp, color = palette.inkMuted)
      androidx.compose.foundation.layout.Spacer(Modifier.weight(1f))
      IconButton(onClick = {
        onPresentationModeChange(
          if (presentationMode == ArticleListPresentationMode.CompactList) ArticleListPresentationMode.Card
          else ArticleListPresentationMode.CompactList,
        )
      }, modifier = Modifier.size(30.dp)) {
        Icon(
          if (presentationMode == ArticleListPresentationMode.Card) Icons.Outlined.ViewAgenda else Icons.AutoMirrored.Outlined.ViewList,
          contentDescription = "切换布局",
          tint = palette.inkSecondary,
          modifier = Modifier.size(18.dp),
        )
      }
      IconButton(onClick = {}, modifier = Modifier.size(30.dp)) {
        Icon(Icons.Outlined.Search, contentDescription = "搜索", tint = palette.inkSecondary, modifier = Modifier.size(18.dp))
      }
      Box(
        modifier = Modifier
          .size(30.dp)
          .clip(RoundedCornerShape(8.dp))
          .background(palette.accentSoftPill)
          .border(1.dp, palette.accentBorder, RoundedCornerShape(8.dp)),
        contentAlignment = Alignment.Center,
      ) {
        Icon(Icons.Outlined.Add, contentDescription = "快速采集", tint = palette.accentText, modifier = Modifier.size(17.dp))
      }
      Box {
        IconButton(onClick = { menuExpanded = true }, modifier = Modifier.size(40.dp)) {
          Icon(Icons.Outlined.MoreVert, contentDescription = "更多与设置", tint = palette.inkSecondary, modifier = Modifier.size(22.dp))
        }
        LibraryMoreMenu(
          expanded = menuExpanded,
          onDismissRequest = { menuExpanded = false },
          anchorWidth = 40.dp,
          activeJobCount = 2,
          onOpenTasks = {},
          onOpenSettings = {},
          onCheckUpdate = {},
          onOpenAbout = {},
        )
      }
    }
    androidx.compose.material3.HorizontalDivider(color = palette.hairline, thickness = 0.8.dp)
    }
    LazyColumn(
      modifier = Modifier.fillMaxSize(),
      contentPadding = PaddingValues(start = 14.dp, end = 14.dp, top = 10.dp, bottom = 92.dp),
      verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
      if (presentationMode == ArticleListPresentationMode.CompactList) {
        items(articles) { article ->
          QiankunjieCompactArticleRow(
            article = article,
            onOpen = {},
            highlighted = article.id == UiLabFixtures.library.first().id,
          )
        }
      } else {
        items(articles) { article ->
          QiankunjieArticleCard(
            article = article,
            onOpen = {},
            highlighted = article.id == UiLabFixtures.library.first().id,
          )
        }
      }
    }
  }
}

@Composable
private fun UiLabArchive(initialMenuExpanded: Boolean = false) {
  val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  var selecting by remember { mutableStateOf(initialMenuExpanded) }
  var bulkMenuExpanded by remember { mutableStateOf(initialMenuExpanded) }
  Scaffold(
    containerColor = palette.listBackground,
    topBar = {
      Column(modifier = Modifier.fillMaxWidth().background(palette.canvasBackground).windowInsetsPadding(WindowInsets.statusBars)) {
        Row(
          modifier = Modifier.fillMaxWidth().height(46.dp).padding(start = 14.dp, end = 8.dp),
          verticalAlignment = Alignment.CenterVertically,
          horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
          androidx.compose.foundation.Image(
            painter = androidx.compose.ui.res.painterResource(com.idickies.storing.R.drawable.brand_logo),
            contentDescription = "乾坤戒品牌标志",
            modifier = Modifier.size(24.dp),
          )
          Box(modifier = Modifier.weight(1f)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
              Text("归档", style = MaterialTheme.typography.titleMedium, fontSize = 16.sp, fontWeight = androidx.compose.ui.text.font.FontWeight.Bold, color = palette.inkPrimary)
              Text("48 篇", fontSize = 11.5.sp, color = palette.inkMuted)
            }
          }
          LibraryTopBarIcon(icon = Icons.AutoMirrored.Outlined.ViewList, contentDescription = "切换列表布局", onClick = {})
          LibraryTopBarIcon(icon = Icons.Outlined.Search, contentDescription = "搜索", onClick = {})
          Box(
            modifier = Modifier.size(30.dp).clip(RoundedCornerShape(8.dp)).background(palette.accentSoftPill).border(1.dp, palette.accentBorder, RoundedCornerShape(8.dp)),
            contentAlignment = Alignment.Center,
          ) {
            Icon(Icons.Outlined.Add, contentDescription = "快速采集", tint = palette.accentText, modifier = Modifier.size(17.dp))
          }
          LibraryTopBarIcon(icon = Icons.Outlined.MoreVert, contentDescription = "更多与设置", onClick = {}, iconSize = 20.dp)
        }
        HorizontalDivider(color = palette.hairline, thickness = 0.8.dp)
      }
    },
    bottomBar = { UiLabArchiveDock() },
  ) { padding ->
    LazyColumn(
      modifier = Modifier.fillMaxSize().padding(top = padding.calculateTopPadding()),
      contentPadding = PaddingValues(start = 14.dp, end = 14.dp, top = 10.dp, bottom = 96.dp),
      verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
      item {
        Column(modifier = Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
          Row(
            modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
            horizontalArrangement = Arrangement.spacedBy(6.dp),
            verticalAlignment = Alignment.CenterVertically,
          ) {
            LibraryCatChip(label = "全部", selected = true, onClick = {})
            UiLabFixtures.categories.filter { it.isActive }.take(4).forEach { category ->
              LibraryCatChip(
                label = category.name,
                selected = false,
                dotColor = runCatching { Color(android.graphics.Color.parseColor(category.color)) }.getOrNull(),
                onClick = {},
              )
            }
            Box(
              modifier = Modifier.height(28.dp).clip(RoundedCornerShape(7.dp)).clickable {}.padding(horizontal = 8.dp),
              contentAlignment = Alignment.Center,
            ) {
              Text("管理", fontSize = 11.sp, lineHeight = 14.sp, color = palette.accentText)
            }
          }
          Row(
            modifier = Modifier.fillMaxWidth().height(32.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically,
          ) {
            AndroidBulkActionBar(
              view = LibraryView.Archive,
              isSelecting = selecting,
              menuExpanded = bulkMenuExpanded,
              selectedIds = if (selecting) setOf(UiLabFixtures.archive.first().id) else emptySet(),
              selectedArticles = if (selecting) listOf(UiLabFixtures.archive.first()) else emptyList(),
              runningAction = null,
              result = null,
              exportJob = null,
              downloadingExport = false,
              onEnter = { selecting = true },
              onExit = { selecting = false; bulkMenuExpanded = false },
              onMenuExpandedChange = { bulkMenuExpanded = it },
              onToggle = {},
              onSelectAll = {},
              onInvert = {},
              onAction = { _, _ -> },
              onDismissResult = {},
              onDownloadExport = {},
              onDismissExportJob = {},
            )
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
              LibraryToolChip(label = "排序", leading = Icons.AutoMirrored.Outlined.Sort, trailing = Icons.Outlined.ArrowDownward, onClick = {})
              LibraryToolChip(label = "来源", leading = Icons.Outlined.FilterList, onClick = {})
              LibraryToolChip(label = "标签", leading = Icons.AutoMirrored.Outlined.Label, onClick = {})
            }
          }
        }
      }
      items(UiLabFixtures.archive) { article ->
        QiankunjieCompactArticleRow(article = article, onOpen = {})
      }
    }
  }
}

@Composable
private fun UiLabArchiveDock() {
  val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  QiankunjieCompactBottomBar(
    trailing = {
      Box(
        modifier = Modifier.size(48.dp).clip(RoundedCornerShape(18.dp)).background(palette.accentGold).border(1.dp, palette.accentBorder, RoundedCornerShape(18.dp)),
        contentAlignment = Alignment.Center,
      ) {
        IconButton(onClick = {}) {
          Icon(Icons.Outlined.Add, contentDescription = "采集", tint = palette.onAccentGold, modifier = Modifier.size(22.dp))
        }
      }
    },
  ) {
    CompactBottomBarItem(label = "收件箱", icon = Icons.Outlined.Inbox, selected = false, modifier = androidx.compose.ui.Modifier.weight(1f), onClick = {})
    CompactBottomBarItem(label = "收藏", icon = Icons.Outlined.StarBorder, selected = false, modifier = androidx.compose.ui.Modifier.weight(1f), onClick = {})
    CompactBottomBarItem(label = "归档", icon = Icons.Outlined.Archive, selected = true, modifier = androidx.compose.ui.Modifier.weight(1f), onClick = {})
    CompactBottomBarItem(label = "发布", icon = Icons.Outlined.Public, selected = false, modifier = androidx.compose.ui.Modifier.weight(1f), onClick = {})
  }
}

@Composable
private fun UiLabReader(initialMenuExpanded: Boolean = false) {
  val readerColorScheme = if (isQiankunjieDarkTheme()) com.idickies.storing.reader.ReaderColorScheme.Dark else com.idickies.storing.reader.ReaderColorScheme.Light
  val readerContext = androidx.compose.ui.platform.LocalContext.current
  val coverDataUri = remember {
    val bytes = readerContext.resources.openRawResource(com.idickies.storing.R.drawable.ui_lab_cover_orca).use { it.readBytes() }
    "data:image/png;base64," + android.util.Base64.encodeToString(bytes, android.util.Base64.NO_WRAP)
  }
  val readerThemeStyle = com.idickies.storing.ui.theme.QiankunjieTheme.palette.style
  Scaffold(
    topBar = {
      com.idickies.storing.ui.QiankunjieReaderTopBar(
        crumb = "收件箱 / ${UiLabFixtures.readerTitle}",
        articleActive = true,
        analysisActive = false,
        deepAnalysisStatus = "succeeded",
        onBack = {},
        onOpenOriginal = {},
        onOpenAnalysis = {},
        actions = {
          UiLabReaderOverflowActions(analysisMode = false, initiallyExpanded = initialMenuExpanded)
        },
      )
    },
    bottomBar = {
      ReaderActionBar(
        originalUrl = "https://mp.weixin.qq.com/s/example",
        isFavorited = false,
        isArchived = false,
        shareEnabled = true,
        onOpenOriginal = {},
        onFavorite = {},
        onArchive = {},
        onShare = {},
      )
    },
  ) { padding ->
    val readerBottomPx = (padding.calculateBottomPadding().value.roundToInt() + 24).coerceAtLeast(108)
    Column(modifier = Modifier.fillMaxSize().padding(top = padding.calculateTopPadding())) {
      val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
      Box(modifier = Modifier.fillMaxWidth().height(2.dp).background(palette.hairline)) {
        Box(
          modifier = Modifier
            .fillMaxWidth(0.42f)
            .height(2.dp)
            .background(Brush.horizontalGradient(listOf(palette.accentGold, palette.accentJade))),
        )
      }
    AndroidView(
      factory = { context ->
        android.webkit.WebView(context).apply {
          ReaderWebView.configure(this, onOpenExternalUrl = {})
          val heroImage = coverDataUri
          val headerHtml = com.idickies.storing.reader.ReaderDocument.buildArticleHeader(
            article = com.idickies.storing.library.ArticleDetail(
              id = 9001,
              title = UiLabFixtures.readerTitle,
              source = "微信公众号",
              author = "刘小排r",
              publishTime = "2026-12-03T07:33:00+08:00",
              coverImage = heroImage,
              contentHtml = UiLabReaderFixture.capturedHtml,
              aiSummary = UiLabFixtures.readerSummary,
              aiStatus = "succeeded",
              aiTags = listOf("阅读", "产品设计"),
              deepAnalysis = com.idickies.storing.library.DeepAnalysisSummary(
                hasDeepAnalysis = true,
                status = "succeeded",
              ),
            ),
            colorScheme = readerColorScheme,
            isOfflineAvailable = false,
            themeStyle = readerThemeStyle,
          )
          ReaderWebView.loadCapturedHtml(
            this,
            UiLabReaderFixture.capturedHtml,
            readerColorScheme,
            headerHtml = headerHtml,
            themeStyle = readerThemeStyle,
            bottomPaddingPx = readerBottomPx,
          )
        }
      },
      modifier = Modifier.fillMaxSize(),
    )
    }
  }
}

@Composable
private fun UiLabReaderOverflowActions(
  analysisMode: Boolean,
  initiallyExpanded: Boolean,
) {
  val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  var expanded by remember { mutableStateOf(initiallyExpanded) }
  Box {
    IconButton(onClick = { expanded = true }, modifier = Modifier.size(32.dp)) {
      Icon(Icons.Outlined.MoreVert, contentDescription = "更多阅读操作", tint = palette.inkSecondary, modifier = Modifier.size(18.dp))
    }
    QiankunjieOverflowMenu(
      expanded = expanded,
      onDismissRequest = { expanded = false },
      anchorWidth = 32.dp,
      menuWidth = 216.dp,
    ) {
      if (analysisMode) {
        QiankunjieMenuItem(text = "重新生成深度解析", icon = Icons.Outlined.Sync, onClick = { expanded = false })
        QiankunjieMenuDivider()
      }
      QiankunjieMenuItem(text = "分享原网页", icon = Icons.Outlined.IosShare, onClick = { expanded = false })
      QiankunjieMenuItem(text = "修改标题", icon = Icons.Outlined.Edit, onClick = { expanded = false })
      QiankunjieMenuItem(text = "收藏", icon = Icons.Outlined.StarBorder, onClick = { expanded = false })
      QiankunjieMenuItem(text = "归档并分类", icon = Icons.Outlined.Archive, onClick = { expanded = false })
      QiankunjieMenuDivider()
      if (analysisMode) {
        QiankunjieMenuItem(text = "删除深度解析报告", icon = Icons.Outlined.DeleteOutline, danger = true, onClick = { expanded = false })
      }
      QiankunjieMenuItem(text = "删除", icon = Icons.Outlined.DeleteOutline, danger = true, onClick = { expanded = false })
      QiankunjieMenuItem(text = "永久删除", icon = Icons.Outlined.DeleteForever, danger = true, onClick = { expanded = false })
    }
  }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun UiLabCollect() {
  var url by rememberSaveable { mutableStateOf("https://mp.weixin.qq.com/s/clipboard-example") }
  val sheetState = androidx.compose.material3.rememberModalBottomSheetState(skipPartiallyExpanded = true)
  Box(modifier = Modifier.fillMaxSize()) {
    // V1 采集面板打开时，资料库仍作为被遮罩的背景，而不是空画布。
    UiLabLibrary(ArticleListPresentationMode.CompactList, onPresentationModeChange = {})
    val sheetPalette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
    androidx.compose.material3.ModalBottomSheet(
      onDismissRequest = {},
      sheetState = sheetState,
      containerColor = sheetPalette.elevatedSurface,
      shape = RoundedCornerShape(topStart = 22.dp, topEnd = 22.dp),
      dragHandle = {
        Column(modifier = Modifier.fillMaxWidth()) {
          Box(
            modifier = Modifier
              .fillMaxWidth()
              .height(1.dp)
              .background(
                androidx.compose.ui.graphics.Brush.horizontalGradient(
                  listOf(Color.Transparent, sheetPalette.accentBorder, Color.Transparent),
                ),
              ),
          )
          Box(modifier = Modifier.fillMaxWidth().height(18.dp), contentAlignment = Alignment.Center) {
            Box(
              modifier = Modifier
                .size(width = 32.dp, height = 3.5.dp)
                .background(sheetPalette.hairlineStrong, RoundedCornerShape(99.dp)),
            )
          }
        }
      },
    ) {
      com.idickies.storing.ui.QuickCollectSheetContent(
        url = url,
        onUrlChange = { url = it },
        clipboardUrl = "https://mp.weixin.qq.com/s/clipboard-example",
        submitting = false,
        message = null,
        submissionAccepted = false,
        onSubmit = {},
        onDismiss = {},
        onPasteFromClipboard = {},
        recentJobTitle = "谷歌 Stitch Skills 拆解",
        recentJobStatus = "✓ 已入收件箱",
      )
    }
  }
}

@Composable
private fun UiLabSettings() {
  val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  QiankunjieSettingsScreen(
    checkingUpdate = false,
    themeMode = if (isQiankunjieDarkTheme()) ThemeMode.Dark else ThemeMode.Light,
    onThemeModeChange = {},
    themeStyle = palette.style,
    onThemeStyleChange = {},
    uiScale = com.idickies.storing.ui.theme.UiScalePreset.Standard,
    onUiScaleChange = {},
    showReaderProgress = true,
    onShowReaderProgressChange = {},
    readingJournal = com.idickies.storing.ui.ReadingJournalSnapshot(todayCount = 3, streakDays = 5),
    expandedSettingsSections = setOf(
      com.idickies.storing.ui.SettingsSection.Appearance,
      com.idickies.storing.ui.SettingsSection.About,
    ),
    onToggleSettingsSection = {},
    onCheckUpdate = {},
    updateSource = com.idickies.storing.update.UpdateSource.Official,
    onUpdateSourceChange = {},
    onOpenReaderSettings = {},
    onOpenChangePassword = {},
    onOpenOfflineContent = {},
    onOpenMcp = {},
    onOpenAi = {},
    onOpenCategoryManagement = {},
    onOpenAdmin = null,
    biometricAvailable = false,
    biometricEnabled = false,
    onBiometricEnabledChange = {},
    onOpenDeviceSessions = {},
    onLogout = {},
    onBack = {},
  )
}


@Composable
private fun UiLabShare(captureMode: Boolean) {
  var scene by rememberSaveable { mutableStateOf(ShareLabScene.Single.key) }
  val shareState = remember(scene) { UiLabShareFixtures.stateFor(scene) }
  Box(modifier = Modifier.fillMaxSize()) {
    UiLabShareBackdrop()
    ShareReceiverSheetBackdropAndPanel(
      state = shareState,
      sheetVisible = true,
      animationsEnabled = false,
      onSelect = {},
      onDismissRequest = {},
      onSubmit = {},
    )
    if (!captureMode) {
      Row(
        modifier = Modifier
          .align(Alignment.TopStart)
          .statusBarsPadding()
          .fillMaxWidth()
          .horizontalScroll(rememberScrollState())
          .padding(start = 12.dp, end = 12.dp, top = 48.dp),
        horizontalArrangement = Arrangement.spacedBy(6.dp),
      ) {
        ShareLabScene.entries.forEach { candidate ->
          FilterChip(
            selected = scene == candidate.key,
            onClick = { scene = candidate.key },
            label = { Text(candidate.title) },
          )
        }
      }
    }
  }
}

private enum class ShareLabScene(val key: String, val title: String) {
  Single("single", "微信单链接"),
  Multi("multi", "多链接单选"),
  Files("files", "文件 / ZIP"),
  Error("error", "未识别态"),
}

private object UiLabShareFixtures {
  private const val WECHAT_URL = "https://mp.weixin.qq.com/s/AQG1TwoUNGqBk5EsNwGqvQ"
  private val multiUrls = listOf(
    WECHAT_URL,
    "https://github.com/nicbarker/clay",
    "https://sspai.com/post/98412",
  )
  private val files = listOf(
    SharedImportFile("产品评审讨论记录.zip", File("/tmp/ui-lab/产品评审讨论记录.zip"), 2_516_582),
    SharedImportFile("架构白板手稿.png", File("/tmp/ui-lab/架构白板手稿.png"), 884_736),
  )

  fun stateFor(scene: String): ShareReceiverSheetState = when (scene) {
    ShareLabScene.Multi.key -> ShareReceiverSheetState(
      urls = multiUrls,
      selectedUrl = multiUrls.first(),
    )
    ShareLabScene.Files.key -> ShareReceiverSheetState(importFiles = files)
    ShareLabScene.Error.key -> ShareReceiverSheetState()
    else -> ShareReceiverSheetState(
      urls = listOf(WECHAT_URL),
      selectedUrl = WECHAT_URL,
      shareTitle = "把复杂状态收敛到单一可信源的工程实践",
    )
  }
}

/** 模拟分享来源：一层极简的微信深色阅读页，用于验证蒙层下透出原 App 的真实观感。 */
@Composable
private fun UiLabShareBackdrop() {
  val background = Color(0xFF11141B)
  val ink = Color(0xFFEDEFF2)
  val muted = Color(0xFF9CA3AF)
  Column(
    modifier = Modifier
      .fillMaxSize()
      .background(background)
      .statusBarsPadding()
      .padding(horizontal = 16.dp, vertical = 18.dp),
    verticalArrangement = Arrangement.spacedBy(8.dp),
  ) {
    Row(
      modifier = Modifier.fillMaxWidth(),
      horizontalArrangement = Arrangement.SpaceBetween,
      verticalAlignment = Alignment.CenterVertically,
    ) {
      Text(
        text = "架构实践手记",
        fontSize = 12.5.sp,
        fontWeight = androidx.compose.ui.text.font.FontWeight.SemiBold,
        color = ink,
      )
      Text(text = "···", fontSize = 14.sp, color = ink)
    }
    HorizontalDivider(thickness = 1.dp, color = Color(0x24FFFFFF))
    Text(
      text = "把复杂状态收敛到单一可信源的工程实践",
      fontSize = 16.sp,
      lineHeight = 22.sp,
      fontWeight = androidx.compose.ui.text.font.FontWeight.Bold,
      color = ink,
      modifier = Modifier.padding(top = 4.dp),
    )
    Text(
      text = "公众号 · 架构实践手记 · 昨天 21:40",
      fontSize = 11.sp,
      color = muted,
    )
    listOf(0.96f, 0.88f, 0.92f, 0.72f, 0.9f, 0.84f).forEach { fraction ->
      Box(
        modifier = Modifier
          .fillMaxWidth(fraction)
          .height(9.dp)
          .background(Color(0x26FFFFFF), RoundedCornerShape(5.dp)),
      )
    }
  }
}

@Composable
private fun UiLabStates() {
  val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  Surface(color = palette.listBackground, modifier = Modifier.fillMaxSize()) {
    Column(
      modifier = Modifier
        .fillMaxSize()
        .statusBarsPadding()
        .navigationBarsPadding()
        .padding(horizontal = 16.dp, vertical = 14.dp),
      verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
      Text("状态反馈", fontSize = 16.sp, fontWeight = androidx.compose.ui.text.font.FontWeight.Bold, color = palette.inkPrimary)
      Surface(
        modifier = Modifier.fillMaxWidth(),
        color = palette.elevatedSurface,
        shape = RoundedCornerShape(12.dp),
        border = androidx.compose.foundation.BorderStroke(1.dp, palette.hairline),
      ) {
        LibraryEmptyState(view = LibraryView.Inbox, isSearchResult = false, onAction = {})
      }
      Surface(
        modifier = Modifier.fillMaxWidth().height(360.dp),
        color = palette.elevatedSurface,
        shape = RoundedCornerShape(12.dp),
        border = androidx.compose.foundation.BorderStroke(1.dp, palette.hairline),
      ) {
        ArticleDetailSkeleton()
      }
    }
  }
}

@Composable
private fun UiLabTasks() {
  val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  val jobs = listOf(
    com.idickies.storing.network.MobileCollectJob(
      id = 1,
      url = "https://example.com/long-form",
      normalizedUrl = "example.com/long-form",
      status = "running",
      stage = "capture",
      title = "一篇较长的网页文章标题",
    ),
    com.idickies.storing.network.MobileCollectJob(
      id = 2,
      url = "https://notebook.example/article",
      normalizedUrl = "notebook.example/article",
      status = "completed",
      stage = "completed",
      articleId = 101,
      title = "知识管理的长期价值",
    ),
    com.idickies.storing.network.MobileCollectJob(
      id = 3,
      url = "https://archive.example/unavailable",
      normalizedUrl = "archive.example/unavailable",
      status = "failed",
      stage = "failed",
      title = "页面暂时无法访问",
      errorSummary = "页面暂时无法访问，可稍后重试。",
    ),
  )
  Surface(color = palette.listBackground, modifier = Modifier.fillMaxSize()) {
    Column(
      modifier = Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding(),
    ) {
      CollectJobsSheetContent(
        state = CollectJobsUiState(jobs = jobs, loading = false),
        onClearFinished = {},
        onRetry = {},
        onOpenArticle = {},
      )
    }
  }
}

@Composable
private fun UiLabEmptyLibrary() {
  Column(
    modifier = Modifier
      .fillMaxSize()
      .background(com.idickies.storing.ui.theme.QiankunjieTheme.palette.canvasBackground)
      .padding(horizontal = 16.dp),
    verticalArrangement = Arrangement.Center,
  ) {
    LibraryEmptyState(view = LibraryView.Favorites, isSearchResult = false, onAction = {})
  }
}
