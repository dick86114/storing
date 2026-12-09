package com.idickies.storing.reader

import android.net.Uri
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.WebViewClient
import com.idickies.storing.ui.theme.AppThemeStyle
import kotlin.math.roundToInt

/**
 * 只有真实用户点击的主框架 http/https 链接才允许跳外部浏览器。
 * 初始加载、重定向、脚本跳转与 about:blank 一律拦截。
 */
internal fun shouldOpenExternalLink(
  url: String?,
  isForMainFrame: Boolean,
  hasGesture: Boolean,
): Boolean {
  if (!isForMainFrame || !hasGesture) return false
  val scheme = url?.substringBefore(':')?.lowercase() ?: return false
  return scheme == "http" || scheme == "https"
}

data class ReaderWebViewPolicy(
  val javaScriptEnabled: Boolean,
  val allowFileAccess: Boolean,
  val allowContentAccess: Boolean,
  val domStorageEnabled: Boolean,
  val loadWithOverviewMode: Boolean,
  val useWideViewPort: Boolean,
)

val safeReaderWebViewPolicy = ReaderWebViewPolicy(
  // JS 仅用于本地 CSS 变量热更新与进度换算，外链仍由 hasGesture + http/https 门禁拦截。
  javaScriptEnabled = true,
  allowFileAccess = false,
  allowContentAccess = false,
  domStorageEnabled = false,
  loadWithOverviewMode = false,
  useWideViewPort = false,
)

/** Shared, deliberately limited WebView configuration for server-sanitized captured articles. */
object ReaderWebView {
  private const val baseUrl = "https://storing.idickies.cc"

  fun configure(
    webView: WebView,
    preferences: ReaderPreferences = ReaderPreferences.Default,
    onOpenExternalUrl: (Uri) -> Unit,
    onCategoryReasonRequested: (() -> Unit)? = null,
    onDeepAnalysisRequested: (() -> Unit)? = null,
    offlineResourceLoader: ((Uri) -> WebResourceResponse?)? = null,
    imageCacheLoader: ((WebResourceRequest) -> WebResourceResponse?)? = null,
    onPageFinished: (() -> Unit)? = null,
    onPageCommitVisible: (() -> Unit)? = null,
    onScrollChanged: ((Float) -> Unit)? = null,
    onScrollMetrics: ((dy: Int, scrollY: Int, percentage: Float) -> Unit)? = null,
  ) {
    with(webView.settings) {
      javaScriptEnabled = safeReaderWebViewPolicy.javaScriptEnabled
      allowFileAccess = safeReaderWebViewPolicy.allowFileAccess
      allowContentAccess = safeReaderWebViewPolicy.allowContentAccess
      domStorageEnabled = safeReaderWebViewPolicy.domStorageEnabled
      loadWithOverviewMode = safeReaderWebViewPolicy.loadWithOverviewMode
      useWideViewPort = safeReaderWebViewPolicy.useWideViewPort
      textZoom = preferences.textZoomPercent
    }
    webView.webViewClient = object : WebViewClient() {
      override fun shouldOverrideUrlLoading(view: WebView?, request: WebResourceRequest?): Boolean {
        val uri = request?.url ?: return true
        if (uri.toString() == ReaderDocument.categoryReasonURL) {
          onCategoryReasonRequested?.invoke()
          return true
        }
        if (uri.toString() == ReaderDocument.deepAnalysisURL) {
          onDeepAnalysisRequested?.invoke()
          return true
        }
        if (shouldOpenExternalLink(uri.toString(), request.isForMainFrame, request.hasGesture())) {
          onOpenExternalUrl(uri)
        }
        return true
      }

      override fun shouldInterceptRequest(view: WebView?, request: WebResourceRequest?): WebResourceResponse? {
        val uri = request?.url ?: return super.shouldInterceptRequest(view, request)
        offlineResourceLoader?.invoke(uri)?.let { return it }
        imageCacheLoader?.invoke(request)?.let { return it }
        return super.shouldInterceptRequest(view, request)
      }

      override fun onPageFinished(view: WebView?, url: String?) {
        onPageFinished?.invoke()
      }

      override fun onPageCommitVisible(view: WebView?, url: String?) {
        onPageCommitVisible?.invoke()
      }
    }
    if (onScrollChanged != null || onScrollMetrics != null) {
      webView.setOnScrollChangeListener { _, _, scrollY, _, oldScrollY ->
        val percentage = readerScrollProgress(
          scrollY = webView.scrollY,
          contentHeightCss = webView.contentHeight,
          scale = webView.scale,
          viewHeightPx = webView.height,
        )
        onScrollChanged?.invoke(percentage)
        // scrollY 增大 = 正向阅读更多内容，与底栏收小控制器的 deltaDown 方向一致。
        onScrollMetrics?.invoke(scrollY - oldScrollY, scrollY, percentage)
      }
    }
  }

  /** Restore the reading position as a percentage (0..1) of total scrollable content. */
  fun restoreScrollPosition(webView: WebView, percentage: Float) {
    webView.post {
      webView.scrollTo(
        0,
        readerScrollTarget(
          percentage = percentage,
          contentHeightCss = webView.contentHeight,
          scale = webView.scale,
          viewHeightPx = webView.height,
        ),
      )
    }
  }

  /** 主题 / 深浅 / 字号热更新：复用同一份 CSS，不重新加载 WebView。 */
  fun applyAppearance(
    webView: WebView,
    colorScheme: ReaderColorScheme,
    preferences: ReaderPreferences,
    themeStyle: AppThemeStyle,
    bottomPaddingPx: Int = ReaderDocument.defaultBottomPaddingPx,
  ) {
    webView.settings.textZoom = preferences.textZoomPercent
    val css = ReaderDocument.appearanceCss(colorScheme, themeStyle, preferences, bottomPaddingPx)
    val scheme = if (colorScheme == ReaderColorScheme.Dark) "dark" else "light"
    webView.evaluateJavascript(appearanceScript(css, scheme, bottomPaddingPx), null)
  }

  /** 热同步脚本：重建样式表的同时把底部滚动余量写回 CSS 变量。 */
  internal fun appearanceScript(css: String, scheme: String, bottomPaddingPx: Int): String =
    "(function(){var el=document.getElementById('qiankunjie-mobile-reader');" +
      "if(!el){el=document.createElement('style');el.id='qiankunjie-mobile-reader';document.head.appendChild(el);}" +
      "el.textContent=${jsStringLiteral(css)};" +
      "document.documentElement.style.colorScheme='$scheme';" +
      "document.documentElement.style.setProperty('--qj-bottom-pad','${bottomPaddingPx.coerceAtLeast(0)}px');" +
      "document.body.style.background='var(--qj-bg)';})();"

  /** 纯 Kotlin 的 JS 字符串转义，避免单元测试里依赖未实现的 android org.json。 */
  internal fun jsStringLiteral(value: String): String = buildString {
    append('"')
    value.forEach { c ->
      when (c) {
        '\\' -> append("\\\\")
        '"' -> append("\\\"")
        '\n' -> append("\\n")
        '\r' -> append("\\r")
        '\t' -> append("\\t")
        else -> append(c)
      }
    }
    append('"')
  }

  internal fun readerScrollProgress(
    scrollY: Int,
    contentHeightCss: Int,
    scale: Float,
    viewHeightPx: Int,
  ): Float {
    if (contentHeightCss <= 0 || scale <= 0f || viewHeightPx <= 0) return 0f
    val maxScroll = (contentHeightCss * scale).roundToInt() - viewHeightPx
    if (maxScroll <= 0) return 0f
    return (scrollY.toFloat() / maxScroll).coerceIn(0f, 1f)
  }

  internal fun readerScrollTarget(
    percentage: Float,
    contentHeightCss: Int,
    scale: Float,
    viewHeightPx: Int,
  ): Int {
    if (contentHeightCss <= 0 || scale <= 0f || viewHeightPx <= 0) return 0
    val maxScroll = (contentHeightCss * scale).roundToInt() - viewHeightPx
    if (maxScroll <= 0) return 0
    return (maxScroll * percentage.coerceIn(0f, 1f)).roundToInt()
  }

  fun loadCapturedHtml(
    webView: WebView,
    capturedHtml: String,
    colorScheme: ReaderColorScheme = ReaderColorScheme.Light,
    preferences: ReaderPreferences = ReaderPreferences.Default,
    headerHtml: String = "",
    documentBaseUrl: String = baseUrl,
    themeStyle: AppThemeStyle = AppThemeStyle.ClassicJade,
    bottomPaddingPx: Int = ReaderDocument.defaultBottomPaddingPx,
  ) {
    webView.loadDataWithBaseURL(
      documentBaseUrl,
      ReaderDocument.forWebView(capturedHtml, colorScheme, preferences, headerHtml, themeStyle, bottomPaddingPx),
      "text/html",
      "UTF-8",
      null,
    )
  }
}
