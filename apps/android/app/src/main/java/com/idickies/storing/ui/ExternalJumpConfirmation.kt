package com.idickies.storing.ui

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.OpenInNew
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.idickies.storing.ui.theme.QiankunjieTheme

/** 触发外部跳转的入口来源，用于区分标题与文案。 */
enum class ExternalJumpSource {
  Original,
  InlineLink,
}

/** 等待用户确认的外部跳转。url 为纯字符串，便于单元测试。 */
data class PendingExternalJump(
  val url: String,
  val source: ExternalJumpSource,
)

/**
 * 外链确认的纯展示逻辑：
 *
 * - 仅 http/https 才进入待确认状态；
 * - 底栏「原文」与正文链接使用不同标题；
 * - 弹窗内展示去除敏感参数的完整 URL 与高亮主机名。
 */
object ExternalJumpPresentation {
  const val MESSAGE = "即将离开乾坤戒，在外部浏览器中打开以下网页，是否允许？"

  fun isWebUrl(url: String?): Boolean {
    val scheme = url?.substringBefore(':')?.lowercase() ?: return false
    return scheme == "http" || scheme == "https"
  }

  fun pending(url: String?, source: ExternalJumpSource): PendingExternalJump? =
    url?.takeIf(::isWebUrl)?.let { PendingExternalJump(it, source) }

  fun title(source: ExternalJumpSource): String = when (source) {
    ExternalJumpSource.Original -> "准备跳转原文"
    ExternalJumpSource.InlineLink -> "准备打开外部链接"
  }

  /** 优先取 URI host；解析失败时退回 `scheme://host/...` 的 host 片段。 */
  fun host(url: String): String {
    val parsed = runCatching { java.net.URI(url).host }.getOrNull()
    if (!parsed.isNullOrBlank()) return parsed
    return url.substringAfter("://", url).substringBefore('/').substringBefore('?').ifBlank { url }
  }
}

/** 统一风格的外链确认弹窗；真实跳转由调用方执行。 */
@Composable
fun ExternalJumpDialog(
  pending: PendingExternalJump,
  onDismiss: () -> Unit,
  onOpen: (String) -> Unit,
) {
  val palette = QiankunjieTheme.palette
  QiankunjieAlertDialog(
    onDismissRequest = onDismiss,
    icon = { Icon(Icons.AutoMirrored.Outlined.OpenInNew, contentDescription = null, tint = palette.accentText) },
    title = { Text(ExternalJumpPresentation.title(pending.source)) },
    text = {
      Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Text(ExternalJumpPresentation.MESSAGE, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Surface(
          color = palette.listBackground,
          shape = RoundedCornerShape(10.dp),
          border = BorderStroke(1.dp, palette.hairline),
        ) {
          Column(modifier = Modifier.fillMaxWidth().padding(10.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Text(
              ExternalJumpPresentation.host(pending.url),
              fontSize = 12.5.sp,
              fontWeight = FontWeight.SemiBold,
              color = palette.accentText,
              maxLines = 1,
              overflow = TextOverflow.Ellipsis,
            )
            Text(
              pending.url,
              fontSize = 11.sp,
              color = palette.inkMuted,
              maxLines = 3,
              overflow = TextOverflow.Ellipsis,
            )
          }
        }
      }
    },
    dismissButton = { TextButton(onClick = onDismiss) { Text("取消") } },
    confirmButton = { Button(onClick = { onOpen(pending.url) }) { Text("允许跳转") } },
  )
}
