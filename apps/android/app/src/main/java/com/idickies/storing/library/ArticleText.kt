package com.idickies.storing.library

import java.net.URI
import java.time.Instant
import java.time.LocalDate
import java.time.OffsetDateTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale

private val NAMED_ENTITIES = mapOf(
  "amp" to "&",
  "lt" to "<",
  "gt" to ">",
  "quot" to "\"",
  "apos" to "'",
  "nbsp" to " ",
  "hellip" to "…",
  "mdash" to "—",
  "ndash" to "–",
  "middot" to "·",
  "ldquo" to "“",
  "rdquo" to "”",
  "lsquo" to "‘",
  "rsquo" to "’",
)

/**
 * 列表标题来自服务端 HTML，展示前解码常见实体，避免出现 `&amp;`、`&quot;`
 * 这类噪声。只做文本层解码，不改动原始正文。
 */
fun decodeHtmlEntities(raw: String?): String {
  val text = raw ?: return ""
  if (!text.contains('&')) return text
  val builder = StringBuilder(text.length)
  var index = 0
  while (index < text.length) {
    val ampersand = text.indexOf('&', index)
    if (ampersand < 0) {
      builder.append(text, index, text.length)
      break
    }
    builder.append(text, index, ampersand)
    val semicolon = text.indexOf(';', ampersand + 1)
    if (semicolon < 0 || semicolon - ampersand > 10) {
      builder.append('&')
      index = ampersand + 1
      continue
    }
    val token = text.substring(ampersand + 1, semicolon)
    val decoded = when {
      token.startsWith("#x", ignoreCase = true) ->
        token.drop(2).toIntOrNull(16)?.let { codePoint -> runCatching { String(Character.toChars(codePoint)) }.getOrNull() }
      token.startsWith("#") ->
        token.drop(1).toIntOrNull()?.let { codePoint -> runCatching { String(Character.toChars(codePoint)) }.getOrNull() }
      else -> NAMED_ENTITIES[token.lowercase(Locale.ROOT)]
    }
    if (decoded != null) {
      builder.append(decoded)
      index = semicolon + 1
    } else {
      builder.append('&')
      index = ampersand + 1
    }
  }
  return builder.toString()
}

/**
 * 直观中文日期：当年显示 `12月6日 21:51`，跨年显示 `2025年11月28日`。
 * 列表没有时间时返回 null，不渲染占位。
 */
fun formatChineseArticleDate(
  iso: String?,
  now: LocalDate = LocalDate.now(),
  zoneId: ZoneId = ZoneId.systemDefault(),
): String? {
  val value = iso?.trim()?.takeIf { it.isNotEmpty() } ?: return null
  val instant = runCatching {
    when {
      value.length == 10 -> LocalDate.parse(value).atStartOfDay(zoneId).toInstant()
      else -> OffsetDateTime.parse(value).toInstant()
    }
  }.recoverCatching {
    Instant.parse(value)
  }.getOrNull() ?: return null
  val local = instant.atZone(zoneId)
  return if (local.year == now.year) {
    local.format(DateTimeFormatter.ofPattern("M月d日 HH:mm", Locale.CHINA))
  } else {
    local.format(DateTimeFormatter.ofPattern("yyyy年M月d日", Locale.CHINA))
  }
}

/** 阅读器作者 / 来源去重：`刘小排r` 与 `刘小排` 只保留一项。 */
fun dedupeArticleMeta(values: List<String?>): List<String> {
  val result = mutableListOf<String>()
  values.forEach { raw ->
    val value = raw?.trim()?.takeIf { it.isNotEmpty() } ?: return@forEach
    val duplicate = result.any { existing ->
      existing == value || existing.contains(value) || value.contains(existing)
    }
    if (!duplicate) result += value
  }
  return result
}

/** 正文首图与封面同源判断：忽略协议、查询串和常见尺寸参数。 */
fun isSameArticleImage(first: String?, second: String?): Boolean {
  val a = normalizeImageUrl(first) ?: return false
  val b = normalizeImageUrl(second) ?: return false
  return a == b
}

private fun normalizeImageUrl(raw: String?): String? {
  val value = raw?.trim()?.takeIf { it.isNotEmpty() } ?: return null
  val uri = runCatching { URI(value) }.getOrNull() ?: return value.substringBefore('?')
  val host = uri.host?.removePrefix("www.").orEmpty()
  val path = uri.path.orEmpty()
  return "$host$path".lowercase(Locale.ROOT)
}
