package com.idickies.storing

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.provider.OpenableColumns
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.clickable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.AudioFile
import androidx.compose.material.icons.outlined.Description
import androidx.compose.material.icons.outlined.AddLink
import androidx.compose.material.icons.outlined.Check
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material.icons.outlined.Close
import androidx.compose.material.icons.outlined.ErrorOutline
import androidx.compose.material.icons.outlined.FolderZip
import androidx.compose.material.icons.outlined.Image
import androidx.compose.material.icons.outlined.Link
import androidx.compose.material.icons.outlined.VideoFile
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.scale
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.core.view.WindowCompat
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.lifecycleScope
import com.idickies.storing.collect.ShareCollectViewModel
import com.idickies.storing.collect.SharedImportFile
import com.idickies.storing.collect.SharedUrlExtractor
import com.idickies.storing.ui.LoginScreen
import com.idickies.storing.ui.theme.AppearancePreferences
import com.idickies.storing.ui.theme.QiankunjieTheme
import com.idickies.storing.ui.theme.ThemeMode
import dagger.hilt.android.AndroidEntryPoint
import java.io.File
import kotlin.math.max
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** A lightweight share target that returns to the source app immediately after queueing. */
@AndroidEntryPoint
class ShareReceiverActivity : ComponentActivity() {
  @javax.inject.Inject lateinit var appearancePreferences: AppearancePreferences

  override fun onCreate(savedInstanceState: Bundle?) {
    super.onCreate(savedInstanceState)
    enableEdgeToEdge()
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
      SideEffect {
        val controller = WindowCompat.getInsetsController(window, window.decorView)
        controller.isAppearanceLightStatusBars = !darkTheme
        controller.isAppearanceLightNavigationBars = !darkTheme
      }
      QiankunjieTheme(themeStyle = themeStyle, darkTheme = darkTheme, uiScale = uiScale) {
        val loaded = payload.value
        if (loaded == null) {
          Surface(color = MaterialTheme.colorScheme.surface, modifier = Modifier.fillMaxSize()) {
            Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
              CircularProgressIndicator()
            }
          }
        } else {
          ShareReceiverScreen(
            sharedText = loaded.sharedText,
            importFiles = loaded.importFiles,
            onFinished = ::finish,
          )
        }
      }
    }
    lifecycleScope.launch {
      val loaded = withContext(Dispatchers.IO) { buildSharedImport(sharedIntent) }
      payload.value = loaded
    }
  }

  private data class SharedImportPayload(
    val sharedText: String,
    val importFiles: List<SharedImportFile>,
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
    return SharedImportPayload(sharedText = sharedText, importFiles = importFiles)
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

@Composable
internal fun ShareReceiverScreen(
  sharedText: String,
  importFiles: List<SharedImportFile>,
  onFinished: () -> Unit,
  viewModel: ShareCollectViewModel = hiltViewModel(),
) {
  val state by viewModel.state.collectAsStateWithLifecycle()
  LaunchedEffect(sharedText, importFiles) {
    if (importFiles.isNotEmpty()) viewModel.receiveSharedFiles(importFiles) else viewModel.receiveSharedText(sharedText)
  }
  LaunchedEffect(state.submissionAccepted) {
    if (state.submissionAccepted) onFinished()
  }

  Surface(color = MaterialTheme.colorScheme.surface, modifier = Modifier.fillMaxSize()) {
    if (state.loginRequired) {
      LoginScreen(
        submitting = state.submitting,
        errorMessage = state.message,
        onLogin = viewModel::login,
        onBack = viewModel::cancelLogin,
      )
      return@Surface
    }
    Column(
      modifier = Modifier
        .fillMaxSize()
        .statusBarsPadding()
        .navigationBarsPadding()
        .padding(horizontal = 20.dp, vertical = 20.dp),
    ) {
      ShareReceiverHeader(hasFiles = importFiles.isNotEmpty())
      Spacer(Modifier.size(24.dp))
      AnimatedContent(
        targetState = importFiles.isNotEmpty() || state.urls.isNotEmpty(),
        transitionSpec = { fadeIn(tween(180)) + scaleIn(initialScale = 0.98f) togetherWith fadeOut(tween(100)) + scaleOut(targetScale = 0.98f) },
        label = "shareReceiverContent",
        modifier = Modifier.weight(1f),
      ) { hasContent ->
        if (hasContent && importFiles.isNotEmpty()) {
          ShareReceiverFileSelection(
            files = importFiles,
            message = state.message,
          )
        } else if (hasContent) {
          ShareReceiverUrlSelection(
            urls = state.urls,
            selectedUrl = state.selectedUrl,
            message = state.message,
            onSelect = viewModel::select,
          )
        } else {
          ShareReceiverError(
            message = state.message ?: "未识别到可采集的网页链接",
            onFinished = onFinished,
          )
        }
      }
      AnimatedVisibility(
        visible = importFiles.isNotEmpty() || state.urls.isNotEmpty(),
        enter = fadeIn(tween(180)) + scaleIn(initialScale = 0.97f),
        exit = fadeOut(tween(90)) + scaleOut(targetScale = 0.97f),
      ) {
        if (importFiles.isNotEmpty()) {
          ShareReceiverImportActions(
            submitting = state.submitting,
            onCancel = onFinished,
            onSubmit = viewModel::submitImport,
          )
        } else {
          ShareReceiverActions(
            submitting = state.submitting,
            selectedUrl = state.selectedUrl,
            onCancel = onFinished,
            onSubmit = viewModel::submit,
          )
        }
      }
    }
  }
}

@Composable
private fun ShareReceiverHeader(hasFiles: Boolean) {
  Row(
    horizontalArrangement = Arrangement.spacedBy(14.dp),
    verticalAlignment = Alignment.CenterVertically,
  ) {
    Surface(
      color = MaterialTheme.colorScheme.primaryContainer,
      contentColor = MaterialTheme.colorScheme.onPrimaryContainer,
      shape = RoundedCornerShape(20.dp),
      modifier = Modifier.size(60.dp),
    ) {
      Box(contentAlignment = Alignment.Center) {
        Icon(
          if (hasFiles) Icons.Outlined.FolderZip else Icons.Outlined.AddLink,
          contentDescription = null,
          modifier = Modifier.size(28.dp),
        )
      }
    }
    Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
      Text(if (hasFiles) "保存转发内容" else "一键采集", style = MaterialTheme.typography.headlineSmall)
      Text(
        if (hasFiles) "微信内容与媒体将保存到乾坤戒" else "保存网页到你的收件箱",
        color = MaterialTheme.colorScheme.onSurfaceVariant,
        style = MaterialTheme.typography.bodyMedium,
      )
    }
  }
}

@Composable
private fun ShareReceiverFileSelection(
  files: List<SharedImportFile>,
  message: String?,
) {
  Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
    Text(
      if (files.size == 1) "确认要保存的文件" else "确认要保存的文件（${files.size} 个）",
      style = MaterialTheme.typography.titleSmall,
    )
    Text(
      "聊天记录会自动生成摘要，图片和视频会上传到图床。",
      style = MaterialTheme.typography.bodyMedium,
      color = MaterialTheme.colorScheme.onSurfaceVariant,
    )
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
      files.forEach { file -> ShareReceiverFileCard(file = file) }
    }
    message?.let {
      Row(
        modifier = Modifier.padding(top = 4.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalAlignment = Alignment.CenterVertically,
      ) {
        Icon(Icons.Outlined.ErrorOutline, contentDescription = null, tint = MaterialTheme.colorScheme.error, modifier = Modifier.size(18.dp))
        Text(it, color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodySmall)
      }
    }
  }
}

@Composable
private fun ShareReceiverFileCard(file: SharedImportFile) {
  val extension = file.displayName.substringAfterLast('.', "").lowercase()
  val icon = when {
    extension in setOf("jpg", "jpeg", "png", "webp", "gif", "avif", "heic") -> Icons.Outlined.Image
    extension in setOf("mp4", "mov", "m4v", "avi", "mkv") -> Icons.Outlined.VideoFile
    extension in setOf("mp3", "m4a", "aac", "wav", "amr", "silk") -> Icons.Outlined.AudioFile
    extension == "zip" -> Icons.Outlined.FolderZip
    else -> Icons.Outlined.Description
  }

  Card(
    modifier = Modifier.fillMaxWidth(),
    shape = RoundedCornerShape(18.dp),
    colors = CardDefaults.cardColors(
      containerColor = MaterialTheme.colorScheme.surfaceVariant,
      contentColor = MaterialTheme.colorScheme.onSurface,
    ),
    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant),
  ) {
    Row(
      modifier = Modifier.padding(horizontal = 14.dp, vertical = 13.dp),
      horizontalArrangement = Arrangement.spacedBy(12.dp),
      verticalAlignment = Alignment.CenterVertically,
    ) {
      Surface(
        color = MaterialTheme.colorScheme.primaryContainer,
        shape = CircleShape,
        modifier = Modifier.size(36.dp),
      ) {
        Box(contentAlignment = Alignment.Center) {
          Icon(icon, contentDescription = null, tint = MaterialTheme.colorScheme.primary, modifier = Modifier.size(20.dp))
        }
      }
      Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
        Text(file.displayName, style = MaterialTheme.typography.titleSmall, maxLines = 1, overflow = TextOverflow.Ellipsis)
        Text(formatFileSize(file.size), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
      }
    }
  }
}

private fun formatFileSize(size: Long): String {
  if (size < 1024) return "$size B"
  val kb = size / 1024.0
  if (kb < 1024) return String.format(java.util.Locale.US, "%.1f KB", kb)
  val mb = kb / 1024.0
  return String.format(java.util.Locale.US, "%.1f MB", mb)
}

@Composable
private fun ShareReceiverUrlSelection(
  urls: List<String>,
  selectedUrl: String?,
  message: String?,
  onSelect: (String) -> Unit,
) {
  Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
    Text(
      if (urls.size == 1) "确认要保存的网页" else "选择要保存的网页（${urls.size} 个）",
      style = MaterialTheme.typography.titleSmall,
    )
    Text(
      "采集完成后可在收件箱中阅读、归档或生成摘要。",
      style = MaterialTheme.typography.bodyMedium,
      color = MaterialTheme.colorScheme.onSurfaceVariant,
    )
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
      urls.forEach { url ->
        ShareReceiverUrlCard(
          url = url,
          selected = url == selectedUrl,
          onClick = { onSelect(url) },
        )
      }
    }
    message?.let {
      Row(
        modifier = Modifier.padding(top = 4.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalAlignment = Alignment.CenterVertically,
      ) {
        Icon(Icons.Outlined.ErrorOutline, contentDescription = null, tint = MaterialTheme.colorScheme.error, modifier = Modifier.size(18.dp))
        Text(it, color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodySmall)
      }
    }
  }
}

@Composable
private fun ShareReceiverUrlCard(url: String, selected: Boolean, onClick: () -> Unit) {
  val containerColor by animateColorAsState(
    targetValue = if (selected) MaterialTheme.colorScheme.primaryContainer else MaterialTheme.colorScheme.surfaceVariant,
    label = "shareReceiverCardColor",
  )
  val contentColor by animateColorAsState(
    targetValue = if (selected) MaterialTheme.colorScheme.onPrimaryContainer else MaterialTheme.colorScheme.onSurface,
    label = "shareReceiverCardContent",
  )
  val borderColor by animateColorAsState(
    targetValue = if (selected) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.outlineVariant,
    label = "shareReceiverCardBorder",
  )
  val elevation by animateDpAsState(targetValue = if (selected) 3.dp else 0.dp, label = "shareReceiverCardElevation")
  val host = runCatching { Uri.parse(url).host }.getOrNull().orEmpty().removePrefix("www.")

  Card(
    modifier = Modifier.fillMaxWidth().clickable(onClick = onClick),
    shape = RoundedCornerShape(18.dp),
    colors = CardDefaults.cardColors(containerColor = containerColor, contentColor = contentColor),
    border = BorderStroke(1.dp, borderColor),
    elevation = CardDefaults.cardElevation(defaultElevation = elevation),
  ) {
    Row(
      modifier = Modifier.padding(horizontal = 14.dp, vertical = 13.dp),
      horizontalArrangement = Arrangement.spacedBy(12.dp),
      verticalAlignment = Alignment.CenterVertically,
    ) {
      Surface(
        color = if (selected) MaterialTheme.colorScheme.primaryContainer else MaterialTheme.colorScheme.surface,
        shape = CircleShape,
        modifier = Modifier.size(36.dp),
      ) {
        Box(contentAlignment = Alignment.Center) {
          Icon(
            if (selected) Icons.Outlined.Check else Icons.Outlined.Link,
            contentDescription = null,
            tint = if (selected) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.size(20.dp),
          )
        }
      }
      Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
        Text(host.ifBlank { "网页链接" }, style = MaterialTheme.typography.titleSmall, maxLines = 1, overflow = TextOverflow.Ellipsis)
        Text(url, style = MaterialTheme.typography.bodySmall, color = contentColor.copy(alpha = 0.72f), maxLines = 2, overflow = TextOverflow.Ellipsis)
      }
      if (selected) {
        Icon(Icons.Outlined.CheckCircle, contentDescription = "已选择", tint = MaterialTheme.colorScheme.primary, modifier = Modifier.size(21.dp))
      }
    }
  }
}

@Composable
private fun ShareReceiverActions(
  submitting: Boolean,
  selectedUrl: String?,
  onCancel: () -> Unit,
  onSubmit: () -> Unit,
) {
  Surface(
    color = MaterialTheme.colorScheme.surface,
    tonalElevation = 2.dp,
    shape = RoundedCornerShape(22.dp),
    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant),
    modifier = Modifier.fillMaxWidth(),
  ) {
    Row(
      modifier = Modifier.padding(12.dp),
      horizontalArrangement = Arrangement.spacedBy(10.dp),
      verticalAlignment = Alignment.CenterVertically,
    ) {
      TextButton(onClick = onCancel, enabled = !submitting, modifier = Modifier.weight(0.78f)) {
        Icon(Icons.Outlined.Close, contentDescription = null, modifier = Modifier.size(18.dp))
        Spacer(Modifier.size(5.dp))
        Text("取消")
      }
      Button(
        onClick = onSubmit,
        enabled = selectedUrl != null && !submitting,
        modifier = Modifier.weight(1.22f),
        shape = RoundedCornerShape(14.dp),
      ) {
        AnimatedContent(
          targetState = submitting,
          transitionSpec = { fadeIn(tween(100)) togetherWith fadeOut(tween(80)) },
          label = "shareReceiverSubmit",
        ) { isSubmitting ->
          Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            if (isSubmitting) {
              CircularProgressIndicator(modifier = Modifier.size(18.dp), strokeWidth = 2.dp, color = MaterialTheme.colorScheme.onPrimary)
              Text("正在提交…")
            } else {
              Icon(Icons.Outlined.AddLink, contentDescription = null, modifier = Modifier.size(18.dp))
              Text("一键采集")
            }
          }
        }
      }
    }
  }
}

@Composable
private fun ShareReceiverImportActions(
  submitting: Boolean,
  onCancel: () -> Unit,
  onSubmit: () -> Unit,
) {
  Surface(
    color = MaterialTheme.colorScheme.surface,
    tonalElevation = 2.dp,
    shape = RoundedCornerShape(22.dp),
    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant),
    modifier = Modifier.fillMaxWidth(),
  ) {
    Row(
      modifier = Modifier.padding(12.dp),
      horizontalArrangement = Arrangement.spacedBy(10.dp),
      verticalAlignment = Alignment.CenterVertically,
    ) {
      TextButton(onClick = onCancel, enabled = !submitting, modifier = Modifier.weight(0.78f)) {
        Icon(Icons.Outlined.Close, contentDescription = null, modifier = Modifier.size(18.dp))
        Spacer(Modifier.size(5.dp))
        Text("取消")
      }
      Button(
        onClick = onSubmit,
        enabled = !submitting,
        modifier = Modifier.weight(1.22f),
        shape = RoundedCornerShape(14.dp),
      ) {
        AnimatedContent(
          targetState = submitting,
          transitionSpec = { fadeIn(tween(100)) togetherWith fadeOut(tween(80)) },
          label = "shareReceiverImport",
        ) { isSubmitting ->
          Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            if (isSubmitting) {
              CircularProgressIndicator(modifier = Modifier.size(18.dp), strokeWidth = 2.dp, color = MaterialTheme.colorScheme.onPrimary)
              Text("正在上传…")
            } else {
              Icon(Icons.Outlined.CheckCircle, contentDescription = null, modifier = Modifier.size(18.dp))
              Text("保存到乾坤戒")
            }
          }
        }
      }
    }
  }
}

@Composable
private fun ShareReceiverError(message: String, onFinished: () -> Unit) {
  Surface(
    color = MaterialTheme.colorScheme.errorContainer,
    shape = RoundedCornerShape(24.dp),
    modifier = Modifier.fillMaxWidth(),
  ) {
    Column(
      modifier = Modifier.padding(22.dp),
      horizontalAlignment = Alignment.CenterHorizontally,
      verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
      Icon(Icons.Outlined.ErrorOutline, contentDescription = null, tint = MaterialTheme.colorScheme.error, modifier = Modifier.size(34.dp))
      Text("无法采集这条分享", style = MaterialTheme.typography.titleMedium, color = MaterialTheme.colorScheme.onErrorContainer)
      Text(message, color = MaterialTheme.colorScheme.onErrorContainer, style = MaterialTheme.typography.bodyMedium)
      TextButton(onClick = onFinished) { Text("返回原应用") }
    }
  }
}
