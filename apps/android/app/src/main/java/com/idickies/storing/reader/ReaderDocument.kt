package com.idickies.storing.reader

import androidx.compose.ui.graphics.Color
import com.idickies.storing.library.ArticleDetail
import com.idickies.storing.library.dedupeArticleMeta
import com.idickies.storing.library.formatChineseArticleDate
import com.idickies.storing.library.isSameArticleImage
import com.idickies.storing.ui.theme.AppThemeStyle
import com.idickies.storing.ui.theme.QiankunjiePalette
import com.idickies.storing.ui.theme.resolveQiankunjiePalette
import java.util.Locale
import kotlin.math.roundToInt

/**
 * Keeps server-sanitized article markup intact and only adds the mobile
 * constraints that the Web reader applies around the same HTML fragment.
 */
enum class ReaderColorScheme { Light, Dark }

object ReaderDocument {
  const val categoryReasonURL = "qiankunjie-reader://category-reason"

  private fun Color.css(): String {
    fun channel(value: Float): Int = (value.coerceIn(0f, 1f) * 255f).roundToInt()
    return String.format(Locale.US, "#%02X%02X%02X", channel(red), channel(green), channel(blue))
  }

  private fun paletteFor(colorScheme: ReaderColorScheme, themeStyle: AppThemeStyle): QiankunjiePalette =
    resolveQiankunjiePalette(themeStyle, isDark = colorScheme == ReaderColorScheme.Dark)

  private fun paletteVariables(palette: QiankunjiePalette): String = """
  :root {
    --qj-bg: ${palette.canvasBackground.css()};
    --qj-text: ${palette.inkPrimary.css()};
    --qj-secondary: ${palette.inkSecondary.css()};
    --qj-muted: ${palette.inkMuted.css()};
    --qj-hairline: ${palette.hairlineStrong.css()};
    --qj-soft: ${palette.subtleFill.css()};
    --qj-gold: ${palette.accentText.css()};
    --qj-gold-soft: ${palette.accentSoftPill.css()};
    --qj-gold-border: ${palette.accentBorder.css()};
    --qj-jade: ${palette.accentJade.css()};
    --qj-error: ${palette.semanticError.css()};
    --qj-code: ${palette.listBackground.css()};
    --qj-ai-start: ${palette.aiGlowStart.css()};
    --qj-ai-end: ${palette.aiGlowEnd.css()};
  }
""".trimIndent()

  private fun mobileHead(
    colorScheme: ReaderColorScheme,
    themeStyle: AppThemeStyle,
    preferences: ReaderPreferences,
  ): String {
    val palette = paletteFor(colorScheme, themeStyle)
    val variables = paletteVariables(palette)
    val dark = colorScheme == ReaderColorScheme.Dark
    val scheme = if (dark) "dark" else "light"
    return """
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<style id="qiankunjie-mobile-reader">
  $variables
  html, body { width:100%; max-width:100%; margin:0; overflow-x:hidden; }
  html { color-scheme:$scheme; background:var(--qj-bg) !important; -webkit-text-size-adjust:100%; text-size-adjust:100%; }
  body { background:var(--qj-bg) !important; color:var(--qj-text) !important; padding:0 ${preferences.horizontalPaddingPx}px 32px; line-height:${preferences.lineHeight}; }
  body :where(h1,h2,h3,h4,h5,h6,p,li,blockquote,figcaption,td,th,span,strong,em,small,a,code,pre) { color:var(--qj-text) !important; }
  body *:not(img):not(video):not(picture):not(source):not(canvas):not(svg) { background-color:transparent !important; background-image:none !important; }
  body :where(section,article,main,header,footer,div,blockquote,pre,table,thead,tbody,tr,td,th,ul,ol,li,figure,figcaption,aside,nav) { background-color:transparent !important; border-color:var(--qj-hairline) !important; }
  body :where(p,li,blockquote,figcaption,td,th) { line-height:${preferences.lineHeight}; }
  body a { color:var(--qj-gold) !important; }
  body :where(pre,code) { background:var(--qj-code) !important; color:var(--qj-text) !important; }
  body :where(blockquote) { border-left:3px solid var(--qj-gold-border) !important; padding-left:14px !important; color:var(--qj-secondary) !important; }
  body mark { background:var(--qj-gold-soft) !important; color:var(--qj-text) !important; border-radius:4px; }
  img, video, iframe, svg, canvas { display:block; max-width:100% !important; height:auto !important; }
  table { display:block; width:max-content; max-width:none !important; overflow-x:auto; -webkit-overflow-scrolling:touch; border-collapse:collapse; }
  pre, code { white-space:pre-wrap; overflow-wrap:anywhere; }
  blockquote, p, li { overflow-wrap:anywhere; }
  * { box-sizing:border-box; }
$qiankunjieReaderHeader
</style>
""".trimIndent()
  }

  /** 文章详情头部样式，全部读取统一 CSS 变量，四态主题无需重复覆盖。 */
  private val qiankunjieReaderHeader = """
  .qj-header { padding:20px 0 0; margin-bottom:18px; }
  .qj-source-tag { display:inline-flex; align-items:center; gap:4px; font-size:11px; padding:3px 10px; border-radius:99px; font-weight:500; }
  .qj-source-web { background:var(--qj-soft); color:var(--qj-secondary); }
  .qj-source-wechat { background:var(--qj-soft); color:var(--qj-jade); }
  .qj-source-icon { width:12px; height:12px; flex-shrink:0; }
  .qj-cover { display:block; width:100%; aspect-ratio:2.35; object-fit:cover; border-radius:12px; margin:0 0 18px; background:var(--qj-soft); }
  .qj-title { font-size:22px; font-weight:700; line-height:1.32; margin:0 0 12px; font-family:'Noto Serif SC',serif; color:var(--qj-text); }
  .qj-meta { display:flex; align-items:center; gap:8px; font-size:11.5px; margin-bottom:18px; flex-wrap:wrap; color:var(--qj-muted); }
  .qj-meta-source { color:var(--qj-secondary); font-weight:500; }
  .qj-meta-sep { opacity:0.7; }
  .qj-meta-verified { color:var(--qj-gold); font-weight:600; }
  details.qj-ai-card { background:linear-gradient(180deg, var(--qj-ai-start), var(--qj-ai-end)); border-radius:12px; padding:14px 16px; margin-bottom:0; border:1px solid var(--qj-gold-border); position:relative; overflow:hidden; }
  details.qj-ai-card::before { content:''; position:absolute; left:0; right:0; top:0; height:1px; background:linear-gradient(90deg, transparent, var(--qj-gold), transparent); }
  details.qj-ai-card > summary { list-style:none; cursor:pointer; -webkit-tap-highlight-color:transparent; outline:none; }
  details.qj-ai-card > summary::-webkit-details-marker { display:none; }
  .qj-ai-header { display:flex; align-items:center; gap:6px; margin-bottom:8px; }
  .qj-ai-icon { width:14px; height:14px; flex-shrink:0; color:var(--qj-gold); }
  .qj-ai-label { font-size:12px; font-weight:600; color:var(--qj-gold); }
  .qj-ai-spacer { flex:1 1 auto; }
  .qj-ai-status { display:inline-flex; align-items:center; border-radius:99px; padding:2px 8px; font-size:10px; font-weight:600; line-height:1.4; white-space:nowrap; }
  .qj-ai-status-pending, .qj-ai-status-muted { background:var(--qj-soft); color:var(--qj-secondary); }
  .qj-ai-status-running { background:var(--qj-soft); color:var(--qj-jade); }
  .qj-ai-status-failed { background:var(--qj-soft); color:var(--qj-error); }
  .qj-ai-toggle { margin-left:6px; display:flex; align-items:center; padding:4px; color:var(--qj-muted); }
  .qj-ai-toggle svg { width:16px; height:16px; transition:transform 0.2s ease; }
  details.qj-ai-card:not([open]) .qj-ai-toggle svg { transform:rotate(-90deg); }
  details.qj-ai-card:not([open]) .qj-ai-header { margin-bottom:0; }
  .qj-ai-body { font-size:13px; line-height:1.65; color:var(--qj-secondary); }
  .qj-ai-body p { margin:0; }
  .qj-ai-status-message { margin-top:8px; }
  .qj-ai-error { margin-top:8px; color:var(--qj-error); overflow-wrap:anywhere; }
  .qj-ai-meta { display:flex; flex-wrap:wrap; gap:10px; margin-top:8px; font-size:11px; color:var(--qj-muted); }
  .qj-ai-divider { display:flex; align-items:center; gap:10px; margin:10px 0; height:12px; color:var(--qj-gold); font-size:11px; }
  .qj-ai-divider::before, .qj-ai-divider::after { content:''; flex:1 1 auto; height:1px; background:var(--qj-hairline); }
  .qj-tags { display:flex; gap:6px; flex-wrap:wrap; margin-bottom:14px; }
  .qj-tag { font-size:11px; padding:3px 10px; border-radius:99px; background:var(--qj-gold-soft); color:var(--qj-gold); }
  .qj-offline { font-size:11px; color:var(--qj-jade); margin-bottom:10px; }
  a.qj-category-review { display:inline-flex; align-items:center; gap:4px; padding:4px 10px; border-radius:99px;
    background:var(--qj-gold-soft); color:var(--qj-gold); font-size:12px; font-weight:600; text-decoration:none; line-height:1.4; }
  a.qj-category-review svg { width:12px; height:12px; flex-shrink:0; }
""".trimIndent()

  /** 根据文章详情构建头部 HTML，注入到 WebView 正文前。 */
  fun buildArticleHeader(
    article: ArticleDetail,
    colorScheme: ReaderColorScheme,
    isOfflineAvailable: Boolean,
    isReadingCached: Boolean = false,
    themeStyle: AppThemeStyle = AppThemeStyle.ClassicJade,
  ): String {
    val title = escapeHtml(article.displayTitle)
    val coverHtml = article.coverImage
      ?.trim()
      ?.takeIf { it.isNotEmpty() }
      ?.let { """<img class="qj-cover" src="${escapeHtml(it)}" alt="文章封面" loading="eager">""" }
      .orEmpty()

    val metaParts = buildList {
      article.category?.name?.takeIf { it.isNotBlank() }?.let {
        add("""<span class="qj-meta-source">${escapeHtml(it)}</span>""")
      }
      categoryReviewControl(article.categoryResult)?.let { add(it) }
      dedupeArticleMeta(listOf(article.author, article.source)).forEach { person ->
        add("""<span class="qj-meta-source">${escapeHtml(person)}</span>""")
      }
      (formatChineseArticleDate(article.publishTime) ?: formatChineseArticleDate(article.createdAt))?.let {
        add("<span>${escapeHtml(it)}</span>")
      }
      if (article.deepAnalysis?.status == "succeeded") {
        add("""<span class="qj-meta-verified">✦ 已解析</span>""")
      }
    }
    val metaHtml = if (metaParts.isNotEmpty()) {
      """<div class="qj-meta">${metaParts.joinToString("""<span class="qj-meta-sep">·</span>""")}</div>"""
    } else ""

    val summaryHtml = aiSummaryCard(article)

    val tagsHtml = if (article.aiTags.isNotEmpty()) {
      """<div class="qj-tags">${article.aiTags.joinToString("") { """<span class="qj-tag">${escapeHtml(it)}</span>""" }}</div>"""
    } else ""

    val offlineHtml = when {
      isOfflineAvailable -> """<div class="qj-offline">⤓ 离线已保存</div>"""
      isReadingCached -> """<div class="qj-offline">⤓ 本地缓存</div>"""
      else -> ""
    }

    return """
<div class="qj-header">
  $coverHtml
  <h1 class="qj-title">$title</h1>
  $metaHtml
  $summaryHtml
  $tagsHtml
  $offlineHtml
</div>
""".trimIndent()
  }

  private fun categoryReviewControl(categoryResult: com.idickies.storing.library.ArticleCategoryResult?): String? {
    if (categoryResult?.reviewStatus != "needs_review") return null
    if (categoryResult.reason.isNullOrBlank()) return null
    return """
      <a class="qj-category-review qj-category-review-trigger" href="$categoryReasonURL" aria-label="查看 AI 分类依据">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="10"/><path d="M12 16v-4"/><path d="M12 8h.01"/></svg>
        <span>AI 依据</span>
      </a>
    """.trimIndent()
  }

  private data class AiSummaryStatus(
    val label: String,
    val tone: String,
    val message: String? = null,
  )

  private fun aiSummaryCard(article: ArticleDetail): String {
    val summary = article.aiSummary?.trim()?.takeIf { it.isNotEmpty() }
    val status = when (article.aiStatus) {
      "queued" -> AiSummaryStatus("排队中", "pending", "正在准备摘要…")
      "running" -> AiSummaryStatus("生成中", "running", "正在生成 AI 摘要…")
      "failed" -> AiSummaryStatus("生成失败", "failed")
      "not_configured" -> AiSummaryStatus("未配置模型", "muted", "还没有配置模型，生成已跳过")
      "disabled" -> AiSummaryStatus("自动生成已关闭", "muted", "自动生成已关闭")
      else -> null
    }
    if (summary == null && status == null) return ""

    val statusBadge = status?.let {
      """<span class="qj-ai-status qj-ai-status-${it.tone}">${escapeHtml(it.label)}</span>"""
    }.orEmpty()
    val body = buildList {
      if (summary != null) add("""<p>${escapeHtml(summary)}</p>""")
      if (summary == null && status?.message != null) {
        add("""<div class="qj-ai-status-message">${escapeHtml(status.message)}</div>""")
      }
      if (article.aiStatus == "failed") {
        val detail = article.aiErrorMessage?.takeIf { it.isNotBlank() }
          ?.let { message -> article.aiErrorCode?.takeIf { it.isNotBlank() }?.let { "$it：$message" } ?: message }
          ?: article.aiErrorCode?.takeIf { it.isNotBlank() }
          ?: "生成失败"
        add("""<div class="qj-ai-error">${escapeHtml(detail)}</div>""")
      }
      val meta = buildList {
        article.aiModel?.takeIf { it.isNotBlank() }?.let { add("模型：${escapeHtml(it)}") }
        article.aiTotalTokens?.let { add("用量：$it tokens") }
      }
      if (meta.isNotEmpty()) add("""<div class="qj-ai-meta">${meta.joinToString("") { "<span>$it</span>" }}</div>""")
    }.joinToString("")

    return """
      <details class="qj-ai-card" open>
        <summary class="qj-ai-header">
          <svg class="qj-ai-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 3l1.9 5.8a1 1 0 0 0 .3.3L20 11l-5.8 1.9a1 1 0 0 0-.3.3L12 19l-1.9-5.8a1 1 0 0 0-.3-.3L4 11l5.8-1.9a1 1 0 0 0 .3-.3z"/><path d="M5 3v4"/><path d="M19 17v4"/><path d="M3 5h4"/><path d="M17 19h4"/></svg>
          <span class="qj-ai-label">AI 摘要</span>
          <span class="qj-ai-spacer"></span>
          $statusBadge
          <span class="qj-ai-toggle"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M6 9l6 6 6-6"/></svg></span>
        </summary>
        <div class="qj-ai-body">$body</div>
      </details>
      <div class="qj-ai-divider">✦</div>
    """.trimIndent()
  }

  private fun escapeHtml(text: String): String =
    text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;").replace("'", "&#39;")

  fun forWebView(
    capturedHtml: String,
    colorScheme: ReaderColorScheme = ReaderColorScheme.Light,
    preferences: ReaderPreferences = ReaderPreferences.Default,
    headerHtml: String = "",
    themeStyle: AppThemeStyle = AppThemeStyle.ClassicJade,
  ): String {
    val mobileHead = mobileHead(colorScheme, themeStyle, preferences)
    val cover = coverUrlFromHeader(headerHtml)
    val bodyHtml = stripLeadingDuplicateCover(capturedHtml, cover)
    val body = if (headerHtml.isNotEmpty()) "$headerHtml\n$bodyHtml" else bodyHtml
    val trimmed = body.trim()
    if (trimmed.contains("<head", ignoreCase = true)) {
      return trimmed.replaceFirst(Regex("</head\\s*>", RegexOption.IGNORE_CASE), "$mobileHead</head>")
    }
    if (trimmed.contains("<html", ignoreCase = true)) {
      val openingHtml = Regex("<html[^>]*>", RegexOption.IGNORE_CASE).find(trimmed)?.value
      if (openingHtml != null) return trimmed.replaceFirst(openingHtml, "$openingHtml<head>$mobileHead</head>")
    }
    return "<!doctype html><html><head>$mobileHead</head><body>$trimmed</body></html>"
  }

  private fun coverUrlFromHeader(headerHtml: String): String? {
    val match = Regex(
      "<img[^>]*class=\"qj-cover\"[^>]*src=\"([^\"]+)\"",
      RegexOption.IGNORE_CASE,
    ).find(headerHtml)
    return match?.groupValues?.getOrNull(1)
  }

  /** 正文首图与封面同源时跳过首图，避免上下连出两张相同封面。 */
  internal fun stripLeadingDuplicateCover(capturedHtml: String, coverUrl: String?): String {
    if (coverUrl.isNullOrBlank()) return capturedHtml
    val firstImage = Regex("<img\\b[^>]*>", RegexOption.IGNORE_CASE).find(capturedHtml) ?: return capturedHtml
    val src = Regex("""src\s*=\s*["']([^"']+)["']""", RegexOption.IGNORE_CASE)
      .find(firstImage.value)?.groupValues?.getOrNull(1)
    if (!isSameArticleImage(src, coverUrl)) return capturedHtml
    return capturedHtml.removeRange(firstImage.range)
  }
}
