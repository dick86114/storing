package com.idickies.storing.collect

import java.net.URI
import java.util.Locale

/**
 * 系统分享接收页的纯展示逻辑。
 *
 * 这里刻意不依赖 Android framework，方便在 JVM 单元测试中断言微信通道识别、
 * 单选策略与文件类型映射；Compose 页面只负责读取这些结果。
 */

internal const val WECHAT_SOURCE_NAME = "微信公众号"
internal const val WEB_SOURCE_NAME = "网页链接"

internal enum class ShareUrlChannel(val label: String) {
  WechatArticle("微信正文通道"),
  WebMirror("网页完整镜像"),
}

internal enum class ShareFileKind(val label: String) {
  ChatArchive("聊天记录包"),
  Image("图片附件"),
  Video("视频附件"),
  Audio("音频附件"),
  Document("文档"),
}

private val ImageExtensions = setOf("jpg", "jpeg", "png", "webp", "gif", "avif", "heic", "bmp")
private val VideoExtensions = setOf("mp4", "mov", "m4v", "avi", "mkv", "webm")
private val AudioExtensions = setOf("mp3", "m4a", "aac", "wav", "amr", "silk", "ogg", "flac")

/** 取主域名展示；解析失败或空白返回空串。会去掉 `www.` 前缀。 */
internal fun shareUrlHost(url: String): String {
  val raw = url.trim()
  if (raw.isEmpty()) return ""
  val host = runCatching { URI(raw).host }.getOrNull()?.trim()?.lowercase(Locale.US).orEmpty()
  return host.removePrefix("www.")
}

/** 微信公众号正文域（含 `mp.weixin.qq.com` 与 `weixin.qq.com` 子域）。 */
internal fun isWechatArticleUrl(url: String): Boolean {
  val host = shareUrlHost(url)
  if (host.isEmpty()) return false
  return host == "weixin.qq.com" || host.endsWith(".weixin.qq.com")
}

internal fun shareUrlChannel(url: String): ShareUrlChannel =
  if (isWechatArticleUrl(url)) ShareUrlChannel.WechatArticle else ShareUrlChannel.WebMirror

/** 卡片左上角的来源名称：微信文章固定为「微信公众号」，其余取主域名。 */
internal fun shareUrlSourceName(url: String): String =
  if (isWechatArticleUrl(url)) WECHAT_SOURCE_NAME else shareUrlHost(url).ifBlank { WEB_SOURCE_NAME }

internal fun shareFileKind(fileName: String): ShareFileKind {
  val extension = fileName.substringAfterLast('.', "").lowercase(Locale.US)
  return when {
    extension in ImageExtensions -> ShareFileKind.Image
    extension in VideoExtensions -> ShareFileKind.Video
    extension in AudioExtensions -> ShareFileKind.Audio
    extension == "zip" -> ShareFileKind.ChatArchive
    else -> ShareFileKind.Document
  }
}

internal fun shareFileKindLabel(fileName: String): String = shareFileKind(fileName).label

internal fun formatSharedFileSize(size: Long): String {
  if (size < 1024) return "$size B"
  val kb = size / 1024.0
  if (kb < 1024) return "${formatDecimal(kb)} KB"
  val mb = kb / 1024.0
  return "${formatDecimal(mb)} MB"
}

private fun formatDecimal(value: Double): String =
  String.format(Locale.US, "%.1f", value).removeSuffix(".0")

internal fun shareFileSubtitle(fileName: String, size: Long): String =
  "${formatSharedFileSize(size)} · ${shareFileKindLabel(fileName)}"

/**
 * 单链接态绝不显示任何单选对勾；只有多链接才需要右侧单选指示器。
 */
internal fun showsLinkSelectionIndicator(urlCount: Int): Boolean = urlCount > 1

internal fun isLinkSelected(url: String, selectedUrl: String?): Boolean = url == selectedUrl

/**
 * 从 `Intent.EXTRA_SUBJECT` 清洗出可展示的分享标题。
 * 标题等于链接本身、本身就是 URL 或为空时返回 null，且绝不改动提交的纯 URL。
 */
internal fun shareTitleFromSubject(subject: String?, url: String?): String? {
  val title = subject?.trim()?.takeIf { it.isNotEmpty() } ?: return null
  if (title.equals(url?.trim(), ignoreCase = true)) return null
  if (title.startsWith("http://", ignoreCase = true) || title.startsWith("https://", ignoreCase = true)) return null
  return title.take(200)
}
