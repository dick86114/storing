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

// 预编译正则：避免每次构建阅读文档/估算阅读时长时在滚动与重组路径上反复编译。
private val scriptTagRegex = Regex("<script[\\s\\S]*?</script>", RegexOption.IGNORE_CASE)
private val styleTagRegex = Regex("<style[\\s\\S]*?</style>", RegexOption.IGNORE_CASE)
private val htmlTagRegex = Regex("<[^>]+>")
private val htmlEntityRegex = Regex("&[a-zA-Z#0-9]+;")
private val latinWordRegex = Regex("[A-Za-z0-9]+")
private val headCloseRegex = Regex("</head\\s*>", RegexOption.IGNORE_CASE)
private val htmlOpenRegex = Regex("<html[^>]*>", RegexOption.IGNORE_CASE)
private val bodyOpenRegex = Regex("<body\\b[^>]*>", RegexOption.IGNORE_CASE)
private val bodyCloseRegex = Regex("</body\\s*>", RegexOption.IGNORE_CASE)
private val headerCoverRegex = Regex(
  "<img[^>]*class=\"qj-cover\"[^>]*src=\"([^\"]+)\"",
  RegexOption.IGNORE_CASE,
)
private val imageTagRegex = Regex("<img\\b[^>]*>", RegexOption.IGNORE_CASE)
private val imageSrcRegex = Regex("""src\s*=\s*["']([^"']+)["']""", RegexOption.IGNORE_CASE)

object ReaderDocument {
  const val categoryReasonURL = "qiankunjie-reader://category-reason"
  const val deepAnalysisURL = "qiankunjie-reader://deep-analysis"

  private fun Color.css(): String {
    fun channel(value: Float): Int = (value.coerceIn(0f, 1f) * 255f).roundToInt()
    val safeAlpha = alpha.coerceIn(0f, 1f)
    return if (safeAlpha < 0.999f) {
      String.format(Locale.US, "rgba(%d, %d, %d, %.3f)", channel(red), channel(green), channel(blue), safeAlpha)
    } else {
      String.format(Locale.US, "#%02X%02X%02X", channel(red), channel(green), channel(blue))
    }
  }

  private fun paletteFor(colorScheme: ReaderColorScheme, themeStyle: AppThemeStyle): QiankunjiePalette =
    resolveQiankunjiePalette(themeStyle, isDark = colorScheme == ReaderColorScheme.Dark)

  /** 默认正文底部滚动余量：未显式传入时与历史 108px 保持一致。 */
  const val defaultBottomPaddingPx = 108

  private fun paletteVariables(palette: QiankunjiePalette, bottomPaddingPx: Int): String = """
  :root {
    --qj-bottom-pad: ${bottomPaddingPx.coerceAtLeast(0)}px;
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
    bottomPaddingPx: Int,
  ): String = """
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<style id="qiankunjie-mobile-reader">${appearanceCss(colorScheme, themeStyle, preferences, bottomPaddingPx)}</style>
""".trimIndent()

  /** 供 WebView 首次加载与热更新共用的完整 CSS（不含 meta / style 标签）。 */
  internal fun appearanceCss(
    colorScheme: ReaderColorScheme,
    themeStyle: AppThemeStyle,
    preferences: ReaderPreferences,
    bottomPaddingPx: Int = defaultBottomPaddingPx,
  ): String {
    val palette = paletteFor(colorScheme, themeStyle)
    val variables = paletteVariables(palette, bottomPaddingPx)
    val dark = colorScheme == ReaderColorScheme.Dark
    val scheme = if (dark) "dark" else "light"
    return """
  $variables
  html, body { width:100%; max-width:100%; margin:0; overflow-x:hidden; }
  html { color-scheme:$scheme; background:var(--qj-bg) !important; -webkit-text-size-adjust:100%; text-size-adjust:100%; }
  body { background:var(--qj-bg) !important; color:var(--qj-text) !important; padding:0 ${preferences.horizontalPaddingPx}px var(--qj-bottom-pad); line-height:${preferences.lineHeight}; }
  .qj-article-body { width:100%; }
  .qj-article-body :where(h1,h2,h3,h4,h5,h6,p,li,blockquote,figcaption,td,th,span,strong,em,small,a,code,pre) { color:var(--qj-text) !important; }
  .qj-article-body *:not(img):not(video):not(picture):not(source):not(canvas):not(svg) { background-color:transparent !important; background-image:none !important; }
  .qj-article-body :where(section,article,main,header,footer,div,blockquote,pre,table,thead,tbody,tr,td,th,ul,ol,li,figure,figcaption,aside,nav) { background-color:transparent !important; border-color:var(--qj-hairline) !important; }
  .qj-article-body :where(p,li,blockquote,figcaption,td,th) { font-size:14.5px !important; line-height:${preferences.lineHeight}; }
  .qj-article-body a { color:var(--qj-gold) !important; }
  .qj-article-body :where(pre,code) { background:var(--qj-code) !important; color:var(--qj-text) !important; }
  .qj-article-body :where(blockquote) { border-left:3px solid var(--qj-gold-border) !important; padding-left:14px !important; color:var(--qj-secondary) !important; }
  .qj-article-body mark { background:var(--qj-gold-soft) !important; color:var(--qj-text) !important; border-radius:4px; }
  .qj-article-body > :first-child, .qj-article-body > :first-child > :first-child { margin-top:0 !important; padding-top:0 !important; }
  img, video, iframe, svg, canvas { display:block; max-width:100% !important; height:auto !important; }
  table { display:block; width:max-content; max-width:none !important; overflow-x:auto; -webkit-overflow-scrolling:touch; border-collapse:collapse; }
  pre, code { white-space:pre-wrap; overflow-wrap:anywhere; }
  blockquote, p, li { overflow-wrap:anywhere; }
  * { box-sizing:border-box; }
$qiankunjieReaderHeader
""".trimIndent()
  }

  /** 文章详情头部样式，全部读取统一 CSS 变量，四态主题无需重复覆盖。 */
  private val qiankunjieReaderHeader = """
  .qj-header { padding:12px 0 0; margin-bottom:8px; }
  .qj-source-tag { display:inline-flex; align-items:center; gap:4px; font-size:11px; padding:3px 10px; border-radius:99px; font-weight:500; }
  .qj-source-web { background:var(--qj-soft); color:var(--qj-secondary); }
  .qj-source-wechat { background:var(--qj-soft); color:var(--qj-jade); }
  .qj-source-icon { width:12px; height:12px; flex-shrink:0; }
  .qj-cover { display:block; width:100%; aspect-ratio:2.35; object-fit:cover; border-radius:12px; margin:0 0 12px; background:var(--qj-soft); border:1px solid var(--qj-hairline); }
  .qj-title { font-size:19px; font-weight:700; line-height:1.32; margin:0 0 6px; letter-spacing:-0.02em; color:var(--qj-text); }
  .qj-meta { display:flex; align-items:center; gap:8px; font-size:11.5px; margin-bottom:12px; flex-wrap:wrap; color:var(--qj-muted); }
  .qj-meta-source { color:var(--qj-secondary); font-weight:500; }
  .qj-meta-sep { opacity:0.7; }
  .qj-meta-verified { color:var(--qj-gold); font-weight:600; }
  details.qj-ai-card { background:linear-gradient(180deg, var(--qj-ai-start), var(--qj-ai-end)); border-radius:12px; padding:11px 12px; margin-bottom:0; border:1px solid var(--qj-gold-border); position:relative; overflow:hidden; }
  details.qj-ai-card::before { content:''; position:absolute; left:0; right:0; top:0; height:1px; background:linear-gradient(90deg, transparent, var(--qj-gold), transparent); }
  details.qj-ai-card > summary { list-style:none; cursor:pointer; -webkit-tap-highlight-color:transparent; outline:none; }
  details.qj-ai-card > summary::-webkit-details-marker { display:none; }
  .qj-ai-header { display:flex; align-items:center; gap:6px; margin-bottom:8px; }
  .qj-ai-icon { width:14px; height:14px; flex-shrink:0; color:var(--qj-gold); }
  .qj-ai-label { font-size:11.5px; font-weight:700; color:var(--qj-gold); }
  .qj-ai-spacer { flex:1 1 auto; }
  .qj-ai-link { font-size:11px; font-weight:600; color:var(--qj-gold); text-decoration:none; }
  .qj-ai-status { display:inline-flex; align-items:center; border-radius:99px; padding:2px 8px; font-size:10px; font-weight:600; line-height:1.4; white-space:nowrap; }
  .qj-ai-status-pending, .qj-ai-status-muted { background:var(--qj-soft); color:var(--qj-secondary); }
  .qj-ai-status-running { background:var(--qj-soft); color:var(--qj-jade); }
  .qj-ai-status-failed { background:var(--qj-soft); color:var(--qj-error); }
  .qj-ai-toggle { margin-left:6px; display:flex; align-items:center; padding:4px; color:var(--qj-muted); }
  .qj-ai-toggle svg { width:16px; height:16px; transition:transform 0.2s ease; }
  details.qj-ai-card:not([open]) .qj-ai-toggle svg { transform:rotate(-90deg); }
  details.qj-ai-card:not([open]) .qj-ai-header { margin-bottom:0; }
  .qj-ai-body, .qj-ai-body p { font-size:12.5px !important; line-height:1.56 !important; color:var(--qj-secondary); }
  .qj-ai-body p { margin:0; }
  .qj-ai-status-message { margin-top:8px; }
  .qj-ai-error { margin-top:8px; color:var(--qj-error); overflow-wrap:anywhere; }
  .qj-ai-meta { display:flex; flex-wrap:wrap; gap:10px; margin-top:8px; font-size:11px; color:var(--qj-muted); }
  .qj-ai-divider { display:flex; align-items:center; gap:10px; margin:12px 0 10px; height:12px; color:var(--qj-gold); font-size:11px; }
  .qj-ai-divider::before, .qj-ai-divider::after { content:''; flex:1 1 auto; height:1px; background:var(--qj-hairline); }
  .qj-ai-tags { display:flex; flex-wrap:wrap; gap:7px; margin-top:6px; font-size:10.5px; color:var(--qj-muted); }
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
      dedupeArticleMeta(listOf(article.author, article.source)).firstOrNull()?.let { person ->
        add("""<span class="qj-meta-source">${escapeHtml(person)}</span>""")
      }
      (formatChineseArticleDate(article.publishTime) ?: formatChineseArticleDate(article.createdAt))?.let {
        add("<span>${escapeHtml(it)}</span>")
      }
      estimatedReadingMinutes(article.contentHtml ?: article.contentMd)?.let {
        add("<span>约 $it 分钟</span>")
      }
      categoryReviewControl(article.categoryResult)?.let { add(it) }
    }
    val metaHtml = if (metaParts.isNotEmpty()) {
      """<div class="qj-meta">${metaParts.joinToString("""<span class="qj-meta-sep">·</span>""")}</div>"""
    } else ""

    val summaryHtml = aiSummaryCard(article)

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
  $offlineHtml
</div>
""".trimIndent()
  }

  /** 列表 / 阅读器只展示估算值：中文约 400 字/分钟，英文约 220 词/分钟。 */
  internal fun estimatedReadingMinutes(raw: String?): Int? {
    val source = raw?.takeIf { it.isNotBlank() } ?: return null
    val text = source
      .replace(scriptTagRegex, " ")
      .replace(styleTagRegex, " ")
      .replace(htmlTagRegex, " ")
      .replace(htmlEntityRegex, " ")
    val cjkCount = text.count { code ->
      code.code in 0x4E00..0x9FFF || code.code in 0x3400..0x4DBF
    }
    val latinWords = latinWordRegex.findAll(text).count()
    if (cjkCount + latinWords <= 40) return null
    return kotlin.math.ceil(cjkCount / 400.0 + latinWords / 220.0).toInt().coerceAtLeast(1)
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
    val actionHtml = if (summary != null) {
      """<a class="qj-ai-link" href="$deepAnalysisURL">完整解析 →</a>"""
    } else {
      statusBadge
    }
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
      if (article.aiTags.isNotEmpty()) {
        add("""<div class="qj-ai-tags">${article.aiTags.joinToString("") { "<span>#${escapeHtml(it)}</span>" }}</div>""")
      }
    }.joinToString("")

    return """
      <details class="qj-ai-card" open>
        <summary class="qj-ai-header">
          <span class="qj-ai-label">✦ AI 洞察提要</span>
          <span class="qj-ai-spacer"></span>
          $actionHtml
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
    bottomPaddingPx: Int = defaultBottomPaddingPx,
  ): String {
    val mobileHead = mobileHead(colorScheme, themeStyle, preferences, bottomPaddingPx)
    val cover = coverUrlFromHeader(headerHtml)
    val articleHtml = stripLeadingDuplicateCover(capturedHtml, cover).trim()
    val header = headerHtml.trim()
    var document = articleHtml

    if (document.contains("<head", ignoreCase = true)) {
      document = document.replaceFirst(headCloseRegex, "$mobileHead</head>")
    } else if (document.contains("<html", ignoreCase = true)) {
      val openingHtml = htmlOpenRegex.find(document)?.value
      if (openingHtml != null) document = document.replaceFirst(openingHtml, "$openingHtml<head>$mobileHead</head>")
    } else {
      document = "<!doctype html><html><head>$mobileHead</head><body>$document</body></html>"
    }

    val bodyOpen = bodyOpenRegex.find(document)
    if (bodyOpen != null) {
      val insertionStart = bodyOpen.range.last + 1
      val bodyClose = bodyCloseRegex.find(document)
      val insertionEnd = bodyClose?.range?.first ?: document.length
      val inner = document.substring(insertionStart, insertionEnd).trim()
      val bodyHtml = "$header<div class=\"qj-article-body\">$inner</div>"
      return document.substring(0, insertionStart) + bodyHtml + document.substring(insertionEnd)
    }
    return "<!doctype html><html><head>$mobileHead</head><body>$header<div class=\"qj-article-body\">$document</div></body></html>"
  }

  private fun coverUrlFromHeader(headerHtml: String): String? {
    val match = headerCoverRegex.find(headerHtml)
    return match?.groupValues?.getOrNull(1)
  }

  /** 正文首图与封面同源时跳过首图，避免上下连出两张相同封面。 */
  internal fun stripLeadingDuplicateCover(capturedHtml: String, coverUrl: String?): String {
    if (coverUrl.isNullOrBlank()) return capturedHtml
    val firstImage = imageTagRegex.find(capturedHtml) ?: return capturedHtml
    val src = imageSrcRegex.find(firstImage.value)?.groupValues?.getOrNull(1)
    if (!isSameArticleImage(src, coverUrl)) return capturedHtml
    return capturedHtml.removeRange(firstImage.range)
  }
}
