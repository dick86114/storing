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
import com.idickies.storing.ui.LibrarySourceMenu
import com.idickies.storing.ui.LibraryPresentationModeSelector
import com.idickies.storing.ui.LibraryEmptyState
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
  var previewThemeMode by rememberSaveable { mutableStateOf(ThemeMode.System) }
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
          contentPadding = PaddingValues(start = 20.dp, end = 20.dp, top = 12.dp, bottom = 24.dp),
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
  if (captureMode) {
    when (scenario) {
      UiLabScenario.Library -> Box(modifier = Modifier.fillMaxSize()) {
        UiLabLibrary(
          previewPresentationMode,
          onPresentationModeChange = { previewPresentationMode = it },
          initialMenuExpanded = initialMenuExpanded,
        )
        Box(modifier = Modifier.align(Alignment.BottomCenter)) { UiLabLibraryDock() }
      }
      UiLabScenario.Reader -> UiLabReader(initialMenuExpanded)
      UiLabScenario.Settings -> UiLabSettings()
      UiLabScenario.Collect -> UiLabCollect()
      UiLabScenario.Login -> LoginScreen(submitting = false, errorMessage = null, onLogin = {})
      UiLabScenario.Empty -> UiLabEmptyLibrary()
      UiLabScenario.Tasks -> UiLabTasks()
      UiLabScenario.Share -> UiLabShare()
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
                presentationMode = previewPresentationMode,
                onPresentationModeChange = { previewPresentationMode = it },
                themeMode = previewThemeMode,
                onThemeModeChange = { previewThemeMode = it },
                onOpenTasks = {},
                onOpenSettings = {},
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
        UiLabScenario.Search -> Unit
        UiLabScenario.Empty -> UiLabEmptyLibrary()
        UiLabScenario.Reader -> UiLabReader(initialMenuExpanded)
        UiLabScenario.DeepAnalysis -> Unit
        UiLabScenario.Collect -> UiLabCollect()
        UiLabScenario.Poster -> Unit
        UiLabScenario.Share -> UiLabShare()
        UiLabScenario.Tasks -> UiLabTasks()
        UiLabScenario.States -> UiLabStates()
        UiLabScenario.Settings -> UiLabSettings()
        UiLabScenario.Categories,
        UiLabScenario.CategoryPicker,
        UiLabScenario.CategoryManagementError -> Unit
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
) {
  val palette = com.idickies.storing.ui.theme.QiankunjieTheme.palette
  val initialThemeMode = if (isQiankunjieDarkTheme()) ThemeMode.Dark else ThemeMode.Light
  var menuExpanded by remember { mutableStateOf(initialMenuExpanded) }
  var previewThemeMode by remember { mutableStateOf(initialThemeMode) }
  Column(modifier = Modifier.fillMaxSize().background(palette.listBackground)) {
    // V1 资料库顶栏：原版 Logo + 视图名 + 篇数 + 布局/搜索/金色采集
    Column(modifier = Modifier.fillMaxWidth().background(palette.canvasBackground).windowInsetsPadding(WindowInsets.statusBars)) {
    Row(
      modifier = Modifier
        .fillMaxWidth()
        .height(46.dp)
        .padding(start = 14.dp, end = 12.dp),
      verticalAlignment = Alignment.CenterVertically,
      horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
      androidx.compose.foundation.Image(
        painter = androidx.compose.ui.res.painterResource(com.idickies.storing.R.drawable.brand_logo),
        contentDescription = "乾坤戒品牌标志",
        modifier = Modifier.size(24.dp),
      )
      Text("收件箱", style = MaterialTheme.typography.titleMedium, fontWeight = androidx.compose.ui.text.font.FontWeight.Bold)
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
          presentationMode = presentationMode,
          onPresentationModeChange = onPresentationModeChange,
          themeMode = previewThemeMode,
          onThemeModeChange = { previewThemeMode = it },
          onOpenTasks = {},
          onOpenSettings = {},
        )
      }
    }
    androidx.compose.material3.HorizontalDivider(color = palette.hairline, thickness = 0.8.dp)
    }
    LazyColumn(
      modifier = Modifier.fillMaxSize(),
      contentPadding = PaddingValues(start = 10.dp, end = 10.dp, top = 8.dp, bottom = 92.dp),
      verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
      if (presentationMode == ArticleListPresentationMode.CompactList) {
        items(UiLabFixtures.library) { article ->
          QiankunjieCompactArticleRow(
            article = article,
            onOpen = {},
            highlighted = article.id == UiLabFixtures.library.first().id,
          )
        }
      } else {
        items(UiLabFixtures.library) { article ->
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
    Column(modifier = Modifier.fillMaxSize().padding(padding)) {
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
        QiankunjieMenuItem(text = "删除深度解析报告", icon = Icons.Outlined.DeleteOutline, danger = true, onClick = { expanded = false })
        QiankunjieMenuDivider()
      }
      QiankunjieMenuItem(text = "分享原网页", icon = Icons.Outlined.IosShare, onClick = { expanded = false })
      QiankunjieMenuItem(text = "修改标题", icon = Icons.Outlined.Edit, onClick = { expanded = false })
      QiankunjieMenuItem(text = "收藏", icon = Icons.Outlined.FavoriteBorder, onClick = { expanded = false })
      QiankunjieMenuItem(text = "归档并分类", icon = Icons.Outlined.Archive, onClick = { expanded = false })
      QiankunjieMenuDivider()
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
private fun UiLabShare() {
  LazyColumn(
    modifier = Modifier.fillMaxSize(),
    contentPadding = PaddingValues(horizontal = 22.dp, vertical = 20.dp),
    verticalArrangement = Arrangement.spacedBy(16.dp),
  ) {
    item {
      Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
        Surface(color = MaterialTheme.colorScheme.primaryContainer, shape = RoundedCornerShape(18.dp), modifier = Modifier.height(56.dp)) {
          Box(modifier = Modifier.padding(horizontal = 18.dp), contentAlignment = Alignment.Center) {
            Icon(Icons.Outlined.AddLink, contentDescription = null, tint = MaterialTheme.colorScheme.onPrimaryContainer)
          }
        }
        Column {
          Text("从其他应用采集", style = MaterialTheme.typography.headlineSmall)
          Text("网页会保存到你的收件箱", color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodyMedium)
        }
      }
    }
    item { Text("发现 2 个网页链接", style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.primary) }
    items(listOf("https://example.com/long-form-article", "https://example.org/another-reading")) { url ->
      val selected = url.contains("example.com")
      Card(
        modifier = Modifier.fillMaxWidth().clickable { },
        colors = CardDefaults.cardColors(containerColor = if (selected) MaterialTheme.colorScheme.primaryContainer else MaterialTheme.colorScheme.surfaceContainerHigh),
      ) {
        Row(modifier = Modifier.padding(16.dp), horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
          Surface(color = if (selected) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.surfaceVariant, shape = CircleShape, modifier = Modifier.height(38.dp)) {
            Box(modifier = Modifier.padding(horizontal = 10.dp), contentAlignment = Alignment.Center) {
              Icon(if (selected) Icons.Outlined.CheckCircle else Icons.Outlined.Link, contentDescription = null, tint = if (selected) MaterialTheme.colorScheme.onPrimary else MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.height(20.dp))
            }
          }
          Column {
            Text(if (url.contains("example.com")) "example.com" else "example.org", color = MaterialTheme.colorScheme.primary, style = MaterialTheme.typography.labelLarge)
            Text(url, modifier = Modifier.padding(top = 4.dp), maxLines = 1, overflow = TextOverflow.Ellipsis, style = MaterialTheme.typography.bodySmall)
          }
        }
      }
    }
    item {
      Button(onClick = {}, modifier = Modifier.fillMaxWidth()) {
        Icon(Icons.Outlined.AddLink, contentDescription = null, modifier = Modifier.height(18.dp))
        Text("  一键采集")
      }
    }
    item { Text("仅支持公开的 HTTP / HTTPS 网页链接", color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodySmall) }
    item { Text("异常状态示例", style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.error) }
    item {
      Card(colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.errorContainer)) {
        Row(modifier = Modifier.padding(14.dp), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
          Icon(Icons.Outlined.ErrorOutline, contentDescription = null, tint = MaterialTheme.colorScheme.error)
          Text("未识别到可采集的网页链接", color = MaterialTheme.colorScheme.onErrorContainer, style = MaterialTheme.typography.bodyMedium)
        }
      }
    }
  }
}


@Composable
private fun UiLabStates() {
  LazyColumn(
    modifier = Modifier.fillMaxSize(),
    contentPadding = PaddingValues(horizontal = 22.dp, vertical = 20.dp),
    verticalArrangement = Arrangement.spacedBy(16.dp),
  ) {
    item {
      Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text("正文加载骨架", style = MaterialTheme.typography.titleMedium)
        Surface(
          color = MaterialTheme.colorScheme.surface,
          shape = RoundedCornerShape(20.dp),
          modifier = Modifier.fillMaxWidth().height(440.dp),
        ) {
          ArticleDetailSkeleton()
        }
      }
    }
    item {
      Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text("状态反馈", style = MaterialTheme.typography.headlineSmall)
        Text("验证加载、空状态、错误重试与分页反馈。", color = MaterialTheme.colorScheme.onSurfaceVariant)
      }
    }
    item {
      Surface(color = MaterialTheme.colorScheme.primaryContainer, shape = RoundedCornerShape(24.dp), modifier = Modifier.fillMaxWidth()) {
        Row(modifier = Modifier.padding(18.dp), horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
          androidx.compose.material3.CircularProgressIndicator(modifier = Modifier.size(28.dp), strokeWidth = 2.5.dp)
          Column { Text("正在加载收件箱", style = MaterialTheme.typography.titleSmall, color = MaterialTheme.colorScheme.onPrimaryContainer); Text("网络恢复后会自动显示最新内容", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onPrimaryContainer) }
        }
      }
    }
    item {
      Surface(color = MaterialTheme.colorScheme.surfaceContainerHigh, shape = RoundedCornerShape(28.dp), modifier = Modifier.fillMaxWidth()) {
        Column(modifier = Modifier.padding(24.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
          Surface(color = MaterialTheme.colorScheme.primaryContainer, shape = CircleShape, modifier = Modifier.size(62.dp)) { Box(contentAlignment = Alignment.Center) { Icon(Icons.Outlined.TaskAlt, contentDescription = null, modifier = Modifier.size(30.dp), tint = MaterialTheme.colorScheme.onPrimaryContainer) } }
          Text("收件箱还是空的", style = MaterialTheme.typography.titleMedium)
          Text("从浏览器或其他应用分享网页到乾坤戒，内容会出现在这里。", color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodyMedium)
        }
      }
    }
    item {
      Surface(color = MaterialTheme.colorScheme.errorContainer, shape = RoundedCornerShape(28.dp), modifier = Modifier.fillMaxWidth()) {
        Column(modifier = Modifier.padding(22.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
          Icon(Icons.Outlined.ErrorOutline, contentDescription = null, tint = MaterialTheme.colorScheme.error, modifier = Modifier.size(34.dp))
          Text("暂时无法加载", style = MaterialTheme.typography.titleMedium, color = MaterialTheme.colorScheme.onErrorContainer)
          Text("网络连接超时，请检查网络后重新尝试。", color = MaterialTheme.colorScheme.onErrorContainer)
          Button(onClick = {}) { Icon(Icons.Outlined.Replay, contentDescription = null, modifier = Modifier.size(18.dp)); Text("  重新尝试") }
        }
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
  Column(
    modifier = Modifier
      .fillMaxSize()
      .background(palette.listBackground)
      .windowInsetsPadding(WindowInsets.statusBars),
  ) {
    Row(
      modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 8.dp),
      horizontalArrangement = Arrangement.SpaceBetween,
      verticalAlignment = Alignment.CenterVertically,
    ) {
      Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
        Text("采集任务", fontSize = 16.sp, fontWeight = androidx.compose.ui.text.font.FontWeight.Bold, color = palette.inkPrimary)
        Box(
          modifier = Modifier
            .clip(RoundedCornerShape(8.dp))
            .background(palette.accentSoftPill)
            .border(1.dp, palette.accentBorder, RoundedCornerShape(8.dp))
            .padding(horizontal = 8.dp, vertical = 3.dp),
        ) {
          Text("1 进行中", fontSize = 10.5.sp, color = palette.accentText)
        }
      }
      Text("清理已完成", fontSize = 11.sp, color = palette.accentText)
    }
    Column(
      modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp),
      verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
      jobs.forEach { job ->
        com.idickies.storing.ui.CompactCollectJobRow(job = job, onRetry = {}, onOpenArticle = {})
      }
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
