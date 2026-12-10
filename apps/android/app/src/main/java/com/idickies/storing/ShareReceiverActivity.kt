package com.idickies.storing

import android.animation.ValueAnimator
import android.app.Activity
import android.content.Context
import android.content.ContextWrapper
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.OpenableColumns
import android.provider.Settings
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.annotation.RequiresApi
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.AddLink
import androidx.compose.material.icons.outlined.AudioFile
import androidx.compose.material.icons.outlined.Check
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material.icons.outlined.Close
import androidx.compose.material.icons.outlined.Description
import androidx.compose.material.icons.outlined.ErrorOutline
import androidx.compose.material.icons.outlined.FolderZip
import androidx.compose.material.icons.outlined.Image
import androidx.compose.material.icons.outlined.Link
import androidx.compose.material.icons.outlined.VideoFile
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.platform.LocalWindowInfo
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.view.WindowCompat
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.lifecycleScope
import com.idickies.storing.collect.ShareCollectViewModel
import com.idickies.storing.collect.ShareFileKind
import com.idickies.storing.collect.ShareUrlChannel
import com.idickies.storing.collect.SharedImportFile
import com.idickies.storing.collect.SharedUrlExtractor
import com.idickies.storing.collect.WEB_SOURCE_NAME
import com.idickies.storing.collect.isLinkSelected
import com.idickies.storing.collect.isWechatArticleUrl
import com.idickies.storing.collect.shareFileKind
import com.idickies.storing.collect.shareFileSubtitle
import com.idickies.storing.collect.shareTitleFromSubject
import com.idickies.storing.collect.shareUrlChannel
import com.idickies.storing.collect.shareUrlHost
import com.idickies.storing.collect.shareUrlSourceName
import com.idickies.storing.collect.showsLinkSelectionIndicator
import com.idickies.storing.ui.LoginScreen
import com.idickies.storing.ui.theme.AppThemeStyle
import com.idickies.storing.ui.theme.AppearancePreferences
import com.idickies.storing.ui.theme.QiankunjiePalette
import com.idickies.storing.ui.theme.QiankunjieRadius
import com.idickies.storing.ui.theme.QiankunjieTheme
import com.idickies.storing.ui.theme.ThemeMode
import com.idickies.storing.ui.theme.compositeOver
import dagger.hilt.android.AndroidEntryPoint
import java.io.File
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** A lightweight share target that returns to the source app immediately after queueing. */
@AndroidEntryPoint
class ShareReceiverActivity : ComponentActivity() {
  @javax.inject.Inject lateinit var appearancePreferences: AppearancePreferences

  override fun onCreate(savedInstanceState: Bundle?) {
    super.onCreate(savedInstanceState)
    enableEdgeToEdge()
    // 透明分享窗口一律不使用系统左右横滑转场，进退场交给 Compose 的蒙层淡入 + Sheet 上滑。
    disableDefaultActivityTransition(isClose = false)
    // 分享内容（尤其微信 ZIP/视频）的文件流复制放在后台协程，避免大文件在主线程触发 ANR。
    val sharedIntent = intent
    val payload = mutableStateOf<SharedImportPayload?>(null)
    setContent {
      val themeMode by appearancePreferences.themeMode.collectAsStateWithLifecycle()
      val themeStyle by appearancePreferences.themeStyle.collectAsStateWithLifecycle()
      val uiScale by appearancePreferences.uiScale.collectAsStateWithLifecycle()
      val systemDark = isSystemInDarkTheme()
      val darkTheme = when (themeMode) {
        ThemeMode.System -> systemDark
        ThemeMode.Dark -> true
        ThemeMode.Light -> false
      }
      QiankunjieTheme(themeStyle = themeStyle, darkTheme = darkTheme, uiScale = uiScale) {
        val loaded = payload.value
        ShareReceiverScreen(
          sharedText = loaded?.sharedText.orEmpty(),
          importFiles = loaded?.importFiles.orEmpty(),
          shareTitle = loaded?.shareTitle,
          loading = loaded == null,
          onFinished = ::finish,
        )
      }
    }
    lifecycleScope.launch {
      val loaded = withContext(Dispatchers.IO) { buildSharedImport(sharedIntent) }
      payload.value = loaded
    }
  }

  override fun finish() {
    disableDefaultActivityTransition(isClose = true)
    super.finish()
  }

  private fun disableDefaultActivityTransition(isClose: Boolean) {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
      overrideTransitionApi34(isClose)
    } else {
      @Suppress("DEPRECATION")
      overridePendingTransition(0, 0)
    }
  }

  @RequiresApi(Build.VERSION_CODES.UPSIDE_DOWN_CAKE)
  private fun overrideTransitionApi34(isClose: Boolean) {
    overrideActivityTransition(
      if (isClose) OVERRIDE_TRANSITION_CLOSE else OVERRIDE_TRANSITION_OPEN,
      0,
      0,
    )
  }

  private data class SharedImportPayload(
    val sharedText: String,
    val importFiles: List<SharedImportFile>,
    val shareTitle: String?,
  )

  private fun buildSharedImport(intent: Intent?): SharedImportPayload {
    var importFiles = readSharedFiles(intent)
    val sharedText =
      if (importFiles.isEmpty()) {
        intent?.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString().orEmpty()
      } else {
        ""
      }
    // 微信单条文本转发不会生成 ZIP：包装成 TXT 走统一的文本导入管线。
    if (importFiles.isEmpty() && sharedText.isNotBlank() && SharedUrlExtractor.extract(sharedText).isEmpty()) {
      sharedTextAsImportFile(sharedText)?.let { importFiles = listOf(it) }
    }
    val shareTitle = shareTitleFromSubject(
      intent?.getCharSequenceExtra(Intent.EXTRA_SUBJECT)?.toString(),
      SharedUrlExtractor.extract(sharedText).firstOrNull(),
    )
    return SharedImportPayload(sharedText = sharedText, importFiles = importFiles, shareTitle = shareTitle)
  }

  /**
   * content URI 的读取权限只在分享流程存活期间有效，先完整复制到应用私有目录，
   * 再交给 ViewModel 上传，避免界面切换后权限失效导致上传失败。
   */
  private fun readSharedFiles(intent: Intent?): List<SharedImportFile> {
    val uris = when (intent?.action) {
      Intent.ACTION_SEND -> listOfNotNull(readStreamExtra(intent))
      Intent.ACTION_SEND_MULTIPLE -> readStreamExtras(intent)
      else -> emptyList()
    }
    if (uris.isEmpty()) return emptyList()
    val directory = File(cacheDir, "wechat-import").apply { mkdirs() }
    val timestamp = System.currentTimeMillis()
    return uris.mapIndexedNotNull { index, uri ->
      runCatching {
        val displayName = queryDisplayName(uri) ?: uri.lastPathSegment ?: "file-${index + 1}"
        val safeName = displayName.replace(Regex("""[\\/:*?"<>|\u0000-\u001f]"""), "_").ifBlank { "file-${index + 1}" }
        val target = File(directory, "$timestamp-$index-$safeName")
        contentResolver.openInputStream(uri)?.use { input ->
          target.outputStream().use { output -> input.copyTo(output) }
        } ?: return@mapIndexedNotNull null
        SharedImportFile(displayName = safeName, cacheFile = target, size = target.length())
      }.getOrNull()
    }
  }

  @Suppress("DEPRECATION")
  private fun readStreamExtra(intent: Intent?): Uri? = intent?.getParcelableExtra(Intent.EXTRA_STREAM) as? Uri

  @Suppress("DEPRECATION")
  private fun readStreamExtras(intent: Intent?): List<Uri> =
    intent?.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM).orEmpty().filterIsInstance<Uri>()

  private fun queryDisplayName(uri: Uri): String? = runCatching {
    contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
      val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
      if (index >= 0 && cursor.moveToFirst()) cursor.getString(index) else null
    }
  }.getOrNull()

  private fun sharedTextAsImportFile(text: String): SharedImportFile? {
    if (text.isBlank()) return null
    return runCatching {
      val directory = File(cacheDir, "wechat-import").apply { mkdirs() }
      val target = File(directory, "${System.currentTimeMillis()}-share-text.txt")
      target.writeText(text)
      SharedImportFile(
        displayName = "分享文本.txt",
        cacheFile = target,
        size = target.length(),
      )
    }.getOrNull()
  }
}

/** 分享页一次性展示数据，Compose 只读它渲染，不承担任何提交逻辑。 */
internal data class ShareReceiverSheetState(
  val urls: List<String> = emptyList(),
  val selectedUrl: String? = null,
  val importFiles: List<SharedImportFile> = emptyList(),
  val message: String? = null,
  val submitting: Boolean = false,
  val shareTitle: String? = null,
  val loading: Boolean = false,
)

@Composable
internal fun ShareReceiverScreen(
  sharedText: String,
  importFiles: List<SharedImportFile>,
  shareTitle: String?,
  loading: Boolean,
  onFinished: () -> Unit,
  viewModel: ShareCollectViewModel = hiltViewModel(),
) {
  val state by viewModel.state.collectAsStateWithLifecycle()
  val palette = QiankunjieTheme.palette
  val context = LocalContext.current
  val view = LocalView.current
  val animationsEnabled = remember { systemAnimationsEnabled(context) }
  var sheetVisible by remember { mutableStateOf(false) }
  var closing by remember { mutableStateOf(false) }

  LaunchedEffect(sharedText, importFiles, loading) {
    if (loading) return@LaunchedEffect
    if (importFiles.isNotEmpty()) viewModel.receiveSharedFiles(importFiles) else viewModel.receiveSharedText(sharedText)
  }
  LaunchedEffect(Unit) { sheetVisible = true }
  LaunchedEffect(closing) {
    if (closing) {
      if (animationsEnabled) delay(190)
      onFinished()
    }
  }
  LaunchedEffect(state.submissionAccepted) {
    if (state.submissionAccepted && !closing) {
      closing = true
      sheetVisible = false
    }
  }

  val requestDismiss: () -> Unit = {
    if (!closing && !state.submitting) {
      closing = true
      sheetVisible = false
    }
  }

  // 底部 Sheet 顶部恒为深色蒙层 → 状态栏图标用浅色；登录页按主题反色。
  SideEffect {
    val activity = view.context.findActivity() ?: return@SideEffect
    val controller = WindowCompat.getInsetsController(activity.window, activity.window.decorView)
    controller.isAppearanceLightStatusBars = if (state.loginRequired) !palette.isDark else false
    controller.isAppearanceLightNavigationBars = !palette.isDark
  }

  BackHandler(enabled = !state.submitting && !state.loginRequired) { requestDismiss() }

  val files = state.importFiles.ifEmpty { importFiles }
  // ViewModel 还没消化完分享文本的第一帧继续渲染 Sheet 内的加载态，避免闪一下错误卡。
  val awaitingInitialState =
    !loading && files.isEmpty() && state.urls.isEmpty() && state.message == null && sharedText.isNotBlank()
  val showLoading = loading || awaitingInitialState
  AnimatedContent(
    targetState = state.loginRequired,
    transitionSpec = {
      fadeIn(tween(if (animationsEnabled) 180 else 0)) togetherWith
        fadeOut(tween(if (animationsEnabled) 150 else 0))
    },
    label = "shareReceiverAuth",
  ) { loginRequired ->
    if (loginRequired) {
      Surface(color = palette.listBackground, modifier = Modifier.fillMaxSize()) {
        LoginScreen(
          submitting = state.submitting,
          errorMessage = state.message,
          onLogin = viewModel::login,
          onBack = viewModel::cancelLogin,
        )
      }
    } else {
      ShareReceiverSheetBackdropAndPanel(
        state = ShareReceiverSheetState(
          urls = state.urls,
          selectedUrl = state.selectedUrl,
          importFiles = files,
          message = state.message,
          submitting = state.submitting,
          shareTitle = shareTitle,
          loading = showLoading,
        ),
        sheetVisible = sheetVisible,
        animationsEnabled = animationsEnabled,
        onSelect = viewModel::select,
        onDismissRequest = requestDismiss,
        onSubmit = { if (files.isNotEmpty()) viewModel.submitImport() else viewModel.submit() },
      )
    }
  }
}

private fun systemAnimationsEnabled(context: Context): Boolean {
  val scale = Settings.Global.getFloat(
    context.contentResolver,
    Settings.Global.ANIMATOR_DURATION_SCALE,
    1f,
  )
  return scale != 0f && ValueAnimator.areAnimatorsEnabled()
}

private fun Context.findActivity(): Activity? {
  var current: Context = this
  while (current is ContextWrapper) {
    if (current is Activity) return current
    current = current.baseContext
  }
  return current as? Activity
}

/**
 * 方案 A：全屏只绘制深色蒙层 + 底部 Sheet。窗口本身透明，因此蒙层下自然透出原 App。
 */
@Composable
internal fun ShareReceiverSheetBackdropAndPanel(
  state: ShareReceiverSheetState,
  sheetVisible: Boolean,
  onSelect: (String) -> Unit,
  onDismissRequest: () -> Unit,
  onSubmit: () -> Unit,
  animationsEnabled: Boolean = true,
) {
  val palette = QiankunjieTheme.palette
  Box(modifier = Modifier.fillMaxSize()) {
    AnimatedVisibility(
      visible = sheetVisible,
      enter = fadeIn(tween(if (animationsEnabled) 180 else 0)),
      exit = fadeOut(tween(if (animationsEnabled) 150 else 0)),
      modifier = Modifier.fillMaxSize(),
    ) {
      val interaction = remember { MutableInteractionSource() }
      Box(
        modifier = Modifier
          .fillMaxSize()
          .background(shareSheetScrimColor(palette))
          .clickable(interactionSource = interaction, indication = null) { onDismissRequest() },
      )
    }
    AnimatedVisibility(
      visible = sheetVisible,
      enter = slideInVertically(
        animationSpec = tween(if (animationsEnabled) 220 else 0, easing = FastOutSlowInEasing),
        initialOffsetY = { fullHeight -> fullHeight },
      ),
      exit = slideOutVertically(
        animationSpec = tween(if (animationsEnabled) 170 else 0),
        targetOffsetY = { fullHeight -> fullHeight },
      ),
      modifier = Modifier.align(Alignment.BottomCenter),
    ) {
      ShareReceiverSheetContent(
        state = state,
        onSelect = onSelect,
        onDismissRequest = onDismissRequest,
        onSubmit = onSubmit,
      )
    }
  }
}

/** 生产与 UILab 共用的 Sheet 本体（不含蒙层），便于直接预览像素级样式。 */
@Composable
internal fun ShareReceiverSheetContent(
  state: ShareReceiverSheetState,
  onSelect: (String) -> Unit,
  onDismissRequest: () -> Unit,
  onSubmit: () -> Unit,
) {
  val palette = QiankunjieTheme.palette
  val sheetBackground = palette.popoverSurface.compositeOver(palette.canvasBackground)
  val density = LocalDensity.current
  val containerHeight = LocalWindowInfo.current.containerSize.height
  val maxSheetHeight: Dp = with(density) {
    (if (containerHeight > 0) containerHeight * 0.78f else 1600f).toDp()
  }
  Surface(
    color = sheetBackground,
    shape = RoundedCornerShape(topStart = QiankunjieRadius.Sheet, topEnd = QiankunjieRadius.Sheet),
    shadowElevation = 0.dp,
    tonalElevation = 0.dp,
    modifier = Modifier
      .fillMaxWidth()
      .heightIn(max = maxSheetHeight),
  ) {
    Column(modifier = Modifier.navigationBarsPadding()) {
      SheetTopEdge(palette)
      SheetDragHandle(palette)
      SheetHeader(state = state, palette = palette, onDismissRequest = onDismissRequest)
      Spacer(Modifier.height(14.dp))
      val bodyKey = when {
        state.loading -> "loading"
        state.importFiles.isNotEmpty() -> "files"
        state.urls.size == 1 -> "single"
        state.urls.size > 1 -> "multi"
        else -> "error"
      }
      AnimatedContent(
        targetState = bodyKey,
        transitionSpec = { fadeIn(tween(180)) togetherWith fadeOut(tween(120)) },
        modifier = Modifier.weight(1f, fill = false),
        label = "shareReceiverBody",
      ) { key ->
        val bodyModifier = Modifier
          .fillMaxWidth()
          .padding(horizontal = 16.dp)
          .verticalScroll(rememberScrollState())
        when (key) {
          "loading" -> LoadingBody(palette, bodyModifier)
          "files" -> FilesBody(state, palette, bodyModifier)
          "single" -> SingleUrlBody(state, palette, bodyModifier)
          "multi" -> MultiUrlBody(state, palette, bodyModifier, onSelect)
          else -> ErrorBody(state.message, palette, bodyModifier)
        }
      }
      if (!state.loading) {
        SheetActions(
          state = state,
          palette = palette,
          onDismissRequest = onDismissRequest,
          onSubmit = onSubmit,
        )
      }
    }
  }
}

@Composable
private fun SheetTopEdge(palette: QiankunjiePalette) {
  Box(
    modifier = Modifier
      .fillMaxWidth()
      .height(1.dp)
      .background(palette.hairline),
  ) {
    Box(
      modifier = Modifier
        .fillMaxWidth()
        .height(1.dp)
        .padding(horizontal = 18.dp)
        .background(
          Brush.horizontalGradient(
            listOf(Color.Transparent, palette.accentGold.copy(alpha = 0.72f), Color.Transparent),
          ),
        ),
    )
  }
}

@Composable
private fun SheetDragHandle(palette: QiankunjiePalette) {
  Box(
    modifier = Modifier
      .fillMaxWidth()
      .padding(top = 8.dp, bottom = 10.dp),
    contentAlignment = Alignment.Center,
  ) {
    Box(
      modifier = Modifier
        .size(width = 34.dp, height = 4.dp)
        .background(palette.hairlineStrong, RoundedCornerShape(99.dp)),
    )
  }
}

@Composable
private fun SheetHeader(
  state: ShareReceiverSheetState,
  palette: QiankunjiePalette,
  onDismissRequest: () -> Unit,
) {
  val subtitle = when {
    state.loading -> "正在准备分享内容…"
    state.importFiles.isNotEmpty() -> "微信内容与媒体将存入乾坤戒"
    state.urls.isNotEmpty() -> "保存网页至乾坤戒收件箱"
    else -> "未能从分享内容中提取可用资源"
  }
  Row(
    modifier = Modifier
      .fillMaxWidth()
      .padding(horizontal = 16.dp),
    verticalAlignment = Alignment.CenterVertically,
  ) {
    Box(
      modifier = Modifier
        .size(32.dp)
        .background(palette.elevatedSurface, RoundedCornerShape(8.dp))
        .border(1.dp, palette.accentBorder, RoundedCornerShape(8.dp))
        .padding(2.dp),
    ) {
      Image(
        painter = painterResource(R.drawable.brand_logo),
        contentDescription = "乾坤戒品牌标志",
        modifier = Modifier
          .fillMaxSize()
          .clip(RoundedCornerShape(6.dp)),
      )
    }
    Spacer(Modifier.width(10.dp))
    Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
      Text(
        text = "收纳入戒",
        fontSize = 15.sp,
        lineHeight = 19.sp,
        fontWeight = FontWeight.Bold,
        color = palette.inkPrimary,
      )
      Text(
        text = subtitle,
        fontSize = 12.sp,
        lineHeight = 16.sp,
        color = palette.inkMuted,
        maxLines = 1,
        overflow = TextOverflow.Ellipsis,
      )
    }
    Spacer(Modifier.width(8.dp))
    Box(
      modifier = Modifier
        .size(40.dp)
        .clip(CircleShape)
        .clickable(enabled = !state.submitting) { onDismissRequest() }
        .semantics { contentDescription = "关闭" },
      contentAlignment = Alignment.Center,
    ) {
      Box(
        modifier = Modifier
          .size(28.dp)
          .background(palette.subtleFill, CircleShape),
        contentAlignment = Alignment.Center,
      ) {
        Icon(
          Icons.Outlined.Close,
          contentDescription = null,
          tint = palette.inkMuted,
          modifier = Modifier.size(15.dp),
        )
      }
    }
  }
}

@Composable
private fun LoadingBody(palette: QiankunjiePalette, modifier: Modifier) {
  Column(
    modifier = modifier.padding(vertical = 28.dp),
    horizontalAlignment = Alignment.CenterHorizontally,
    verticalArrangement = Arrangement.spacedBy(12.dp),
  ) {
    CircularProgressIndicator(
      modifier = Modifier.size(22.dp),
      strokeWidth = 2.dp,
      color = palette.accentGold,
    )
    Text(
      text = "正在准备分享内容…",
      fontSize = 12.5.sp,
      lineHeight = 18.sp,
      color = palette.inkMuted,
    )
  }
}

@Composable
private fun SingleUrlBody(
  state: ShareReceiverSheetState,
  palette: QiankunjiePalette,
  modifier: Modifier,
) {
  val url = state.urls.firstOrNull() ?: return
  val wechat = isWechatArticleUrl(url)
  Column(
    modifier = modifier.padding(bottom = 2.dp),
    verticalArrangement = Arrangement.spacedBy(10.dp),
  ) {
    Text(
      text = "确认要保存的网页",
      style = SectionTitleStyle,
      color = palette.inkPrimary,
    )
    Surface(
      color = palette.accentSoftPill.compositeOver(palette.elevatedSurface),
      shape = RoundedCornerShape(QiankunjieRadius.Card),
      border = BorderStroke(1.5.dp, palette.accentBorder),
      tonalElevation = 0.dp,
      shadowElevation = 0.dp,
      modifier = Modifier.fillMaxWidth(),
    ) {
      Column(
        modifier = Modifier.padding(horizontal = 14.dp, vertical = 13.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
      ) {
        Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
          if (wechat) {
            Icon(
              painter = painterResource(R.drawable.ic_source_wechat),
              contentDescription = "微信公众号",
              tint = Color.Unspecified,
              modifier = Modifier.size(18.dp),
            )
          } else {
            Icon(
              Icons.Outlined.Link,
              contentDescription = null,
              tint = palette.inkSecondary,
              modifier = Modifier.size(16.dp),
            )
          }
          Spacer(Modifier.width(6.dp))
          Text(
            text = shareUrlSourceName(url),
            fontSize = 13.sp,
            lineHeight = 18.sp,
            fontWeight = FontWeight.SemiBold,
            color = palette.inkPrimary,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f, fill = false),
          )
          Spacer(Modifier.width(8.dp))
          ChannelPill(channel = shareUrlChannel(url), palette = palette)
        }
        state.shareTitle?.let { title ->
          Text(
            text = title,
            fontSize = 13.5.sp,
            lineHeight = 19.sp,
            fontWeight = FontWeight.SemiBold,
            color = palette.inkPrimary,
            maxLines = 2,
            overflow = TextOverflow.Ellipsis,
          )
        }
        Text(
          text = shareUrlHost(url).ifBlank { WEB_SOURCE_NAME },
          fontSize = 12.5.sp,
          lineHeight = 17.sp,
          fontWeight = FontWeight.SemiBold,
          color = palette.accentText,
        )
        Text(
          text = url,
          fontSize = 12.sp,
          lineHeight = 18.sp,
          color = palette.inkSecondary,
          maxLines = 3,
          overflow = TextOverflow.Ellipsis,
        )
      }
    }
    state.message?.let { InlineMessage(it, palette) }
    HelperCaption("入戒后可在收件箱离线阅读、归档或生成 AI 洞察", palette)
  }
}

@Composable
private fun MultiUrlBody(
  state: ShareReceiverSheetState,
  palette: QiankunjiePalette,
  modifier: Modifier,
  onSelect: (String) -> Unit,
) {
  Column(
    modifier = modifier.padding(bottom = 2.dp),
    verticalArrangement = Arrangement.spacedBy(8.dp),
  ) {
    Row(
      modifier = Modifier.fillMaxWidth(),
      verticalAlignment = Alignment.CenterVertically,
    ) {
      Text(
        text = "选择要保存的网页（${state.urls.size} 个）",
        style = SectionTitleStyle,
        color = palette.inkPrimary,
        modifier = Modifier.weight(1f),
      )
      Text(
        text = "点击切换链接",
        fontSize = 11.5.sp,
        lineHeight = 16.sp,
        color = palette.inkMuted,
      )
    }
    state.urls.forEach { url ->
      MultiUrlCard(
        url = url,
        selected = isLinkSelected(url, state.selectedUrl),
        showIndicator = showsLinkSelectionIndicator(state.urls.size),
        palette = palette,
        onClick = { onSelect(url) },
      )
    }
    state.message?.let { InlineMessage(it, palette) }
  }
}

@Composable
private fun MultiUrlCard(
  url: String,
  selected: Boolean,
  showIndicator: Boolean,
  palette: QiankunjiePalette,
  onClick: () -> Unit,
) {
  val wechat = isWechatArticleUrl(url)
  Surface(
    color = if (selected) {
      palette.accentSoftPill.compositeOver(palette.elevatedSurface)
    } else {
      palette.elevatedSurface
    },
    shape = RoundedCornerShape(QiankunjieRadius.Card),
    border = BorderStroke(
      width = if (selected) 1.5.dp else 1.dp,
      color = if (selected) palette.accentBorder else palette.hairline,
    ),
    tonalElevation = 0.dp,
    shadowElevation = 0.dp,
    modifier = Modifier
      .fillMaxWidth()
      .clickable(onClick = onClick),
  ) {
    Row(
      modifier = Modifier.padding(horizontal = 12.dp, vertical = 10.dp),
      horizontalArrangement = Arrangement.spacedBy(10.dp),
      verticalAlignment = Alignment.CenterVertically,
    ) {
      Box(
        modifier = Modifier
          .size(30.dp)
          .background(palette.subtleFill, RoundedCornerShape(8.dp)),
        contentAlignment = Alignment.Center,
      ) {
        if (wechat) {
          Icon(
            painter = painterResource(R.drawable.ic_source_wechat),
            contentDescription = "微信公众号",
            tint = Color.Unspecified,
            modifier = Modifier.size(18.dp),
          )
        } else {
          Icon(
            Icons.Outlined.Link,
            contentDescription = null,
            tint = palette.inkSecondary,
            modifier = Modifier.size(16.dp),
          )
        }
      }
      Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
          Text(
            text = shareUrlHost(url).ifBlank { WEB_SOURCE_NAME },
            fontSize = 12.5.sp,
            lineHeight = 17.sp,
            fontWeight = FontWeight.SemiBold,
            color = if (selected) palette.accentText else palette.inkPrimary,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f, fill = false),
          )
          if (wechat) {
            Spacer(Modifier.width(6.dp))
            Text(
              text = "● 微信通道",
              fontSize = 10.5.sp,
              lineHeight = 14.sp,
              fontWeight = FontWeight.SemiBold,
              color = palette.accentJade,
            )
          }
        }
        Text(
          text = url,
          fontSize = 11.5.sp,
          lineHeight = 16.sp,
          color = palette.inkMuted,
          maxLines = 1,
          overflow = TextOverflow.Ellipsis,
        )
      }
      if (showIndicator) {
        SelectionIndicator(selected = selected, palette = palette)
      }
    }
  }
}

@Composable
private fun SelectionIndicator(selected: Boolean, palette: QiankunjiePalette) {
  Box(
    modifier = Modifier
      .size(18.dp)
      .clip(CircleShape)
      .background(if (selected) palette.accentGold else Color.Transparent)
      .border(
        width = 1.5.dp,
        color = if (selected) palette.accentGold else palette.hairlineStrong,
        shape = CircleShape,
      ),
    contentAlignment = Alignment.Center,
  ) {
    if (selected) {
      Icon(
        Icons.Outlined.Check,
        contentDescription = null,
        tint = palette.onAccentGold,
        modifier = Modifier.size(12.dp),
      )
    }
  }
}

@Composable
private fun FilesBody(
  state: ShareReceiverSheetState,
  palette: QiankunjiePalette,
  modifier: Modifier,
) {
  val files = state.importFiles
  Column(
    modifier = modifier.padding(bottom = 2.dp),
    verticalArrangement = Arrangement.spacedBy(10.dp),
  ) {
    Text(
      text = if (files.size == 1) "确认要保存的文件" else "确认要保存的文件（${files.size} 个）",
      style = SectionTitleStyle,
      color = palette.inkPrimary,
    )
    files.forEach { file -> FileCard(file, palette) }
    state.message?.let { InlineMessage(it, palette) }
    HelperCaption("聊天记录将自动生成摘要，图片与视频同步上传图床", palette)
  }
}

@Composable
private fun FileCard(file: SharedImportFile, palette: QiankunjiePalette) {
  val kind = shareFileKind(file.displayName)
  val isArchive = kind == ShareFileKind.ChatArchive || kind == ShareFileKind.Document
  val icon = when (kind) {
    ShareFileKind.Image -> Icons.Outlined.Image
    ShareFileKind.Video -> Icons.Outlined.VideoFile
    ShareFileKind.Audio -> Icons.Outlined.AudioFile
    ShareFileKind.ChatArchive -> Icons.Outlined.FolderZip
    ShareFileKind.Document -> Icons.Outlined.Description
  }
  val wellColor = if (isArchive) palette.accentSoftPill else palette.accentJade.copy(alpha = 0.12f)
  val tint = if (isArchive) palette.accentText else palette.accentJade
  Surface(
    color = palette.elevatedSurface,
    shape = RoundedCornerShape(QiankunjieRadius.Card),
    border = BorderStroke(1.dp, palette.hairline),
    tonalElevation = 0.dp,
    shadowElevation = 0.dp,
    modifier = Modifier.fillMaxWidth(),
  ) {
    Row(
      modifier = Modifier.padding(horizontal = 12.dp, vertical = 11.dp),
      horizontalArrangement = Arrangement.spacedBy(10.dp),
      verticalAlignment = Alignment.CenterVertically,
    ) {
      Box(
        modifier = Modifier
          .size(34.dp)
          .background(wellColor, RoundedCornerShape(8.dp)),
        contentAlignment = Alignment.Center,
      ) {
        Icon(icon, contentDescription = null, tint = tint, modifier = Modifier.size(17.dp))
      }
      Column(modifier = Modifier.weight(1f)) {
        Text(
          text = file.displayName,
          fontSize = 13.sp,
          lineHeight = 18.sp,
          fontWeight = FontWeight.SemiBold,
          color = palette.inkPrimary,
          maxLines = 1,
          overflow = TextOverflow.Ellipsis,
        )
        Text(
          text = shareFileSubtitle(file.displayName, file.size),
          fontSize = 11.5.sp,
          lineHeight = 16.sp,
          color = palette.inkMuted,
          maxLines = 1,
          overflow = TextOverflow.Ellipsis,
          style = TextStyle(fontFeatureSettings = "tnum"),
        )
      }
    }
  }
}

@Composable
private fun ErrorBody(
  message: String?,
  palette: QiankunjiePalette,
  modifier: Modifier,
) {
  val errorTint = palette.semanticError
  Surface(
    color = errorTint
      .copy(alpha = if (palette.isDark) 0.14f else 0.08f)
      .compositeOver(palette.elevatedSurface),
    shape = RoundedCornerShape(QiankunjieRadius.Card),
    border = BorderStroke(1.dp, errorTint.copy(alpha = 0.26f)),
    tonalElevation = 0.dp,
    shadowElevation = 0.dp,
    modifier = modifier,
  ) {
    Column(
      modifier = Modifier
        .fillMaxWidth()
        .padding(horizontal = 14.dp, vertical = 18.dp),
      horizontalAlignment = Alignment.CenterHorizontally,
      verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
      Box(
        modifier = Modifier
          .size(38.dp)
          .background(palette.elevatedSurface, CircleShape)
          .border(1.dp, errorTint.copy(alpha = 0.26f), CircleShape),
        contentAlignment = Alignment.Center,
      ) {
        Icon(
          Icons.Outlined.ErrorOutline,
          contentDescription = null,
          tint = palette.errorText,
          modifier = Modifier.size(19.dp),
        )
      }
      Text(
        text = "无法采集这条分享",
        fontSize = 14.sp,
        lineHeight = 20.sp,
        fontWeight = FontWeight.Bold,
        color = palette.inkPrimary,
      )
      Text(
        text = message ?: "未识别到有效的网页链接或可导入文件，请返回原应用重新选择分享内容。",
        fontSize = 12.sp,
        lineHeight = 18.sp,
        color = palette.inkSecondary,
        textAlign = TextAlign.Center,
      )
    }
  }
}

@Composable
private fun ChannelPill(channel: ShareUrlChannel, palette: QiankunjiePalette) {
  val wechat = channel == ShareUrlChannel.WechatArticle
  val dotColor = if (wechat) palette.accentJade else palette.inkMuted
  Surface(
    color = if (wechat) palette.accentJade.copy(alpha = 0.12f) else palette.subtleFill,
    shape = RoundedCornerShape(QiankunjieRadius.Control),
  ) {
    Row(
      modifier = Modifier.padding(horizontal = 7.dp, vertical = 2.dp),
      horizontalArrangement = Arrangement.spacedBy(5.dp),
      verticalAlignment = Alignment.CenterVertically,
    ) {
      Box(
        modifier = Modifier
          .size(5.5.dp)
          .background(dotColor, CircleShape),
      )
      Text(
        text = channel.label,
        fontSize = 10.5.sp,
        lineHeight = 14.sp,
        fontWeight = FontWeight.SemiBold,
        color = dotColor,
      )
    }
  }
}

@Composable
private fun InlineMessage(message: String, palette: QiankunjiePalette) {
  Row(
    modifier = Modifier.padding(top = 2.dp),
    horizontalArrangement = Arrangement.spacedBy(6.dp),
    verticalAlignment = Alignment.CenterVertically,
  ) {
    Icon(
      Icons.Outlined.ErrorOutline,
      contentDescription = null,
      tint = palette.errorText,
      modifier = Modifier.size(16.dp),
    )
    Text(
      text = message,
      fontSize = 12.sp,
      lineHeight = 18.sp,
      color = palette.errorText,
    )
  }
}

@Composable
private fun HelperCaption(text: String, palette: QiankunjiePalette) {
  Row(horizontalArrangement = Arrangement.spacedBy(3.dp)) {
    Text(
      text = "✦",
      fontSize = 11.5.sp,
      lineHeight = 16.sp,
      color = palette.accentText,
    )
    Text(
      text = text,
      fontSize = 11.5.sp,
      lineHeight = 16.sp,
      color = palette.inkMuted,
    )
  }
}

@Composable
private fun SheetActions(
  state: ShareReceiverSheetState,
  palette: QiankunjiePalette,
  onDismissRequest: () -> Unit,
  onSubmit: () -> Unit,
) {
  val hasContent = state.importFiles.isNotEmpty() || state.urls.isNotEmpty()
  Column(modifier = Modifier.fillMaxWidth()) {
    Spacer(Modifier.height(12.dp))
    Box(
      modifier = Modifier
        .padding(horizontal = 16.dp)
        .fillMaxWidth()
        .height(1.dp)
        .background(palette.hairline),
    )
    Row(
      modifier = Modifier
        .fillMaxWidth()
        .padding(horizontal = 16.dp)
        .padding(top = 12.dp, bottom = 10.dp),
      horizontalArrangement = Arrangement.spacedBy(10.dp),
      verticalAlignment = Alignment.CenterVertically,
    ) {
      if (!hasContent) {
        SecondaryActionButton(
          text = "返回原应用",
          icon = null,
          onClick = onDismissRequest,
          enabled = true,
          palette = palette,
          modifier = Modifier
            .fillMaxWidth()
            .height(44.dp),
          contentColor = palette.inkPrimary,
        )
      } else {
        SecondaryActionButton(
          text = "取消",
          icon = Icons.Outlined.Close,
          onClick = onDismissRequest,
          enabled = !state.submitting,
          palette = palette,
          modifier = Modifier
            .weight(0.72f)
            .height(44.dp),
          contentColor = palette.inkSecondary,
        )
        PrimaryActionButton(
          state = state,
          palette = palette,
          onClick = onSubmit,
          modifier = Modifier
            .weight(1.28f)
            .height(44.dp),
        )
      }
    }
  }
}

@Composable
private fun SecondaryActionButton(
  text: String,
  icon: androidx.compose.ui.graphics.vector.ImageVector?,
  onClick: () -> Unit,
  enabled: Boolean,
  palette: QiankunjiePalette,
  modifier: Modifier,
  contentColor: Color,
) {
  Button(
    onClick = onClick,
    enabled = enabled,
    shape = RoundedCornerShape(10.dp),
    colors = ButtonDefaults.buttonColors(
      containerColor = palette.subtleFill,
      contentColor = contentColor,
      disabledContainerColor = palette.subtleFill.copy(alpha = 0.5f),
      disabledContentColor = palette.inkMuted,
    ),
    elevation = ButtonDefaults.buttonElevation(
      defaultElevation = 0.dp,
      pressedElevation = 0.dp,
      focusedElevation = 0.dp,
      hoveredElevation = 0.dp,
      disabledElevation = 0.dp,
    ),
    contentPadding = PaddingValues(horizontal = 10.dp),
    modifier = modifier,
  ) {
    if (icon != null) {
      Icon(icon, contentDescription = null, modifier = Modifier.size(16.dp))
      Spacer(Modifier.width(5.dp))
    }
    Text(text = text, style = ActionLabelStyle)
  }
}

@Composable
private fun PrimaryActionButton(
  state: ShareReceiverSheetState,
  palette: QiankunjiePalette,
  onClick: () -> Unit,
  modifier: Modifier,
) {
  val files = state.importFiles.isNotEmpty()
  Button(
    onClick = onClick,
    enabled = !state.submitting,
    shape = RoundedCornerShape(10.dp),
    colors = ButtonDefaults.buttonColors(
      containerColor = palette.accentGold,
      contentColor = palette.onAccentGold,
      disabledContainerColor = palette.accentGold.copy(alpha = 0.4f),
      disabledContentColor = palette.onAccentGold.copy(alpha = 0.6f),
    ),
    elevation = ButtonDefaults.buttonElevation(
      defaultElevation = 0.dp,
      pressedElevation = 0.dp,
      focusedElevation = 0.dp,
      hoveredElevation = 0.dp,
      disabledElevation = 0.dp,
    ),
    contentPadding = PaddingValues(horizontal = 10.dp),
    modifier = modifier,
  ) {
    AnimatedContent(
      targetState = state.submitting,
      transitionSpec = { fadeIn(tween(100)) togetherWith fadeOut(tween(80)) },
      label = "shareReceiverSubmit",
    ) { submitting ->
      Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
        if (submitting) {
          CircularProgressIndicator(
            modifier = Modifier.size(16.dp),
            strokeWidth = 2.dp,
            color = palette.onAccentGold,
          )
          Text(text = if (files) "正在上传…" else "正在提交…", style = ActionLabelStyle)
        } else {
          Icon(
            if (files) Icons.Outlined.CheckCircle else Icons.Outlined.AddLink,
            contentDescription = null,
            modifier = Modifier.size(15.dp),
          )
          Text(text = if (files) "保存到乾坤戒" else "一键采集", style = ActionLabelStyle)
        }
      }
    }
  }
}

private fun shareSheetScrimColor(palette: QiankunjiePalette): Color = when {
  palette.style == AppThemeStyle.ClassicJade && palette.isDark -> Color(0xFF040807).copy(alpha = 0.65f)
  palette.style == AppThemeStyle.ClassicJade -> Color(0xFF111816).copy(alpha = 0.42f)
  palette.isDark -> Color(0xFF06080C).copy(alpha = 0.66f)
  else -> Color(0xFF0C0F15).copy(alpha = 0.42f)
}

private val SectionTitleStyle = TextStyle(
  fontSize = 13.sp,
  lineHeight = 19.sp,
  fontWeight = FontWeight.SemiBold,
)

private val ActionLabelStyle = TextStyle(
  fontSize = 13.5.sp,
  lineHeight = 18.sp,
  fontWeight = FontWeight.SemiBold,
)
