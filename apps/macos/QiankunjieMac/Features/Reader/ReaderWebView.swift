import AppKit
import QiankunjieDesignSystem
import QiankunjieReader
import SwiftUI
import WebKit

/// 只承载服务端正文的受控视图；导航、存储和脚本能力都在这里收紧。
struct ReaderWebView: NSViewRepresentable {
    let html: String
    let contentToken: String
    let savedReadingState: Data?
    let baseURL: URL?
    let websiteDataStore: WKWebsiteDataStore
    let displayStyle: ReaderContentStyle
    var headerHTML: String = ""
    var onProgressChange: @MainActor (Double) -> Void = { _ in }
    var onDeepAnalysisRequest: @MainActor () -> Void = {}
    var onContentReady: @MainActor () -> Void = {}
    let onReadingStateChange: @MainActor (Data, String) -> Void
    let onImageSelected: @MainActor (URL) -> Void

    static func makeConfiguration(
        websiteDataStore: WKWebsiteDataStore
    ) -> WKWebViewConfiguration {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = websiteDataStore
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        configuration.allowsInlinePredictions = false
        return configuration
    }

    func makeNSView(context: Context) -> ReaderWebViewContainer {
        let configuration = Self.makeConfiguration(
            websiteDataStore: websiteDataStore
        )
        configuration.userContentController.add(
            ReaderImageMessageHandler(delegate: context.coordinator),
            name: "readerImage"
        )
        configuration.userContentController.add(
            ReaderProgressMessageHandler(delegate: context.coordinator),
            name: "readerProgress"
        )
        configuration.userContentController.add(
            ReaderPositionMessageHandler(delegate: context.coordinator),
            name: "readerPosition"
        )

        let webView = ReaderWKWebView(
            frame: .zero,
            configuration: configuration
        )
        webView.setValue(false, forKey: "drawsBackground")
        webView.appearance = Self.appearance(for: displayStyle.colorScheme)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = false
        webView.allowsLinkPreview = false
        webView.isInspectable = false
        webView.onReadingStateChange = { state, token in
            context.coordinator.handleReadingState(state, token: token)
        }
        context.coordinator.webView = webView

        let container = ReaderWebViewContainer()
        container.wantsLayer = true
        container.layer?.backgroundColor = NSColor(displayStyle.canvasBackgroundColor).cgColor
        container.translatesAutoresizingMaskIntoConstraints = true
        container.addSubview(webView)
        webView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            webView.topAnchor.constraint(equalTo: container.topAnchor),
            webView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
        webView.loadServerHTML(
            html,
            baseURL: baseURL,
            token: contentToken,
            savedState: savedReadingState,
            displayStyle: displayStyle,
            headerHTML: headerHTML
        )
        return container
    }

    func updateNSView(_ container: ReaderWebViewContainer, context: Context) {
        container.wantsLayer = true
        container.layer?.backgroundColor = NSColor(displayStyle.canvasBackgroundColor).cgColor

        guard let webView = container.subviews.compactMap({ $0 as? ReaderWKWebView }).first else {
            return
        }

        // WKWebView 会被复用，Coordinator 上的回调闭包必须同步到本次 SwiftUI 更新，
        // 否则切文后进度 / 深度解析 / 图片选择仍会回调旧文章的捕获值。
        context.coordinator.updateCallbacks(
            onReadingStateChange: onReadingStateChange,
            onImageSelected: onImageSelected,
            onProgressChange: onProgressChange,
            onDeepAnalysisRequest: onDeepAnalysisRequest,
            onContentReady: onContentReady
        )

        let appearance = Self.appearance(for: displayStyle.colorScheme)
        if webView.appearance?.name != appearance?.name {
            webView.appearance = appearance
        }

        if webView.loadedToken != contentToken {
            webView.loadServerHTML(
                html,
                baseURL: baseURL,
                token: contentToken,
                savedState: savedReadingState,
                displayStyle: displayStyle,
                headerHTML: headerHTML
            )
            return
        } else if webView.loadedHeaderHTML != headerHTML {
            // 深度解析状态等只影响头部时，原位替换 .storing-reader-header，
            // 不再整篇 loadHTMLString 重载正文。
            let token = contentToken
            webView.updateHeaderHTML(headerHTML) { [weak webView] success in
                guard let webView, webView.loadedToken == token else { return }
                if success {
                    // 头部与字号 / 宽度可能在同一次更新里变化，补一次样式应用。
                    webView.apply(displayStyle)
                } else {
                    webView.loadServerHTML(
                        html,
                        baseURL: baseURL,
                        token: contentToken,
                        savedState: savedReadingState,
                        displayStyle: displayStyle,
                        headerHTML: headerHTML
                    )
                }
            }
        } else {
            webView.apply(displayStyle)
        }
    }

    func makeCoordinator() -> ReaderWebViewCoordinator {
        ReaderWebViewCoordinator(
            onReadingStateChange: onReadingStateChange,
            onImageSelected: onImageSelected,
            onProgressChange: onProgressChange,
            onDeepAnalysisRequest: onDeepAnalysisRequest,
            onContentReady: onContentReady
        )
    }

    static func dismantleNSView(
        _ container: ReaderWebViewContainer,
        coordinator: ReaderWebViewCoordinator
    ) {
        guard let webView = container.subviews.compactMap({ $0 as? ReaderWKWebView }).first else {
            return
        }
        webView.stopLoading()
        webView.cancelPendingReadingPositionRestore()
        webView.navigationDelegate = nil
        webView.onReadingStateChange = nil
        let controller = webView.configuration.userContentController
        for name in ["readerImage", "readerProgress", "readerPosition"] {
            controller.removeScriptMessageHandler(forName: name)
        }
        webView.removeFromSuperview()
    }

    /// 让正文 WebView 的外观与应用内“外观”设置保持一致，
    /// 这样原文里的 prefers-color-scheme 分支也会跟着切换。
    private static func appearance(for colorScheme: ColorScheme) -> NSAppearance? {
        NSAppearance(named: colorScheme == .dark ? .darkAqua : .aqua)
    }
}

final class ReaderWebViewContainer: NSView {
    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: NSView.noIntrinsicMetric)
    }
}

struct ReaderContentStyle {
    let font: AppFontPreference
    let contentWidth: ReaderContentWidthPreference
    let measure: ReaderMeasurePreference
    let colorScheme: ColorScheme
    let themeStyle: AppThemeStyle

    init(
        font: AppFontPreference,
        contentWidth: ReaderContentWidthPreference,
        measure: ReaderMeasurePreference = .comfortable,
        colorScheme: ColorScheme = .light,
        themeStyle: AppThemeStyle = .classicJade
    ) {
        self.font = font
        self.contentWidth = contentWidth
        self.measure = measure
        self.colorScheme = colorScheme
        self.themeStyle = themeStyle
    }

    var token: String {
        "\(font.rawValue)-\(contentWidth.rawValue)-\(measure.rawValue)-\(themeName)-\(themeStyle.rawValue)"
    }

    /// 主题名写进 HTML 属性，光标样式和正文脚本都以它为唯一来源。
    var themeName: String {
        colorScheme == .dark ? "dark" : "light"
    }

    var canvasBackgroundColor: Color {
        palette.canvasBackground
    }

    private var palette: ResolvedThemePalette {
        ResolvedThemePalette.resolve(style: themeStyle, colorScheme: colorScheme)
    }

    /// 正文宽度按钮的“宽”放宽至 95%；正常宽度继续使用 62ch/72ch 列宽设置。
    var effectiveMeasure: String {
        contentWidth == .wide ? contentWidth.cssWidth : measure.cssMaxWidth
    }

    private var css: String {
        """
        <style>
          :root {
            --reader-font-size: \(Int(font.pointSize))px;
            --reader-content-width: \(contentWidth.cssWidth);
            --reader-measure: \(effectiveMeasure);
            --reader-dark-background: \(Self.hexString(palette.canvasBackground));
            --reader-dark-text: \(Self.hexString(palette.inkPrimary));
            --reader-dark-accent: \(Self.hexString(palette.accentGold));
            --reader-canvas: \(Self.hexString(palette.canvasBackground));
            --reader-ink: \(Self.hexString(palette.inkPrimary));
            --reader-ink-secondary: \(Self.hexString(palette.inkSecondary));
            --reader-ink-muted: \(Self.hexString(palette.inkMuted));
            --reader-gold: \(Self.hexString(palette.accentGold));
            --reader-gold-soft: \(Self.rgbaString(palette.accentGold, alpha: 0.095));
            --reader-gold-mark: \(Self.rgbaString(palette.accentGold, alpha: 0.18));
            --reader-gold-border: \(Self.rgbaString(palette.accentGold, alpha: 0.30));
            --reader-gold-shimmer: \(Self.rgbaString(palette.accentGold, alpha: 0.45));
            --reader-jade: \(Self.hexString(palette.accentJade));
            --reader-subtle: \(Self.rgbaString(palette.inkPrimary, alpha: 0.045));
            --reader-hairline: \(Self.rgbaString(palette.inkPrimary, alpha: 0.08));
            --reader-ai-start: \(Self.rgbaString(palette.accentGold, alpha: 0.10));
            --reader-ai-end: \(Self.rgbaString(palette.accentJade, alpha: 0.04));
            color-scheme: \(themeName);
          }
          html, body {
            overflow-x: hidden !important;
            background-color: var(--reader-canvas) !important;
          }
          body {
            max-width: var(--reader-measure) !important;
            margin: 0 auto !important;
            padding: 0 24px 64px !important;
            font-family: -apple-system, BlinkMacSystemFont, "PingFang SC", "Hiragino Sans GB", "Microsoft YaHei", sans-serif !important;
            font-size: var(--reader-font-size) !important;
            line-height: 1.8 !important;
            color: var(--reader-ink) !important;
            -webkit-font-smoothing: antialiased;
            user-select: text;
          }
          body, body * {
            min-width: 0 !important;
            overflow-wrap: anywhere !important;
            word-break: break-word !important;
          }
          p { margin: 0 0 1.15em !important; }
          h1, h2, h3, h4 {
            color: var(--reader-ink) !important;
            line-height: 1.36 !important;
            letter-spacing: -0.01em !important;
          }
          h2 { margin-top: 1.8em !important; }
          a { color: var(--reader-gold); text-decoration-thickness: 1px; }
          pre, code {
            white-space: pre-wrap !important;
          }
          pre {
            background: var(--reader-subtle) !important;
            border: 1px solid var(--reader-hairline) !important;
            border-radius: 9px !important;
            padding: 14px 16px !important;
          }
          table {
            display: block !important;
            max-width: 100% !important;
            overflow-x: auto !important;
          }
          body > main,
          body > article {
            max-width: 100% !important;
            margin-inline: auto !important;
          }
          blockquote {
            margin: 20px 0 !important;
            padding: 12px 16px !important;
            border-left: 2.5px solid var(--reader-gold) !important;
            border-radius: 0 7px 7px 0 !important;
            background: var(--reader-subtle) !important;
            color: var(--reader-ink) !important;
          }
          mark {
            background: var(--reader-gold-mark) !important;
            color: var(--reader-ink) !important;
            border-bottom: 1px solid var(--reader-gold-border) !important;
            border-radius: 3px;
            padding: 0 3px;
          }
          .storing-reader-header {
            display: flex !important;
            flex-direction: column !important;
            gap: 6px !important;
            padding: 28px 0 0 !important;
          }
          /* 封面图置顶时，标题头紧随其后，只留极小间距。 */
          .storing-cover + .storing-reader-header {
            padding-top: 4px !important;
          }
          .storing-reader-eyebrow {
            font-size: 11px !important;
            font-weight: 600 !important;
            letter-spacing: 0.12em !important;
            color: var(--reader-gold) !important;
            text-transform: uppercase;
          }
          .storing-reader-title {
            margin: 0 !important;
            font-size: 24px !important;
            line-height: 1.32 !important;
            font-weight: 700 !important;
            letter-spacing: -0.025em !important;
            color: var(--reader-ink) !important;
          }
          .storing-reader-meta {
            display: flex !important;
            flex-wrap: wrap !important;
            align-items: center !important;
            gap: 6px 14px !important;
            font-size: 12px !important;
            color: var(--reader-ink-muted) !important;
            margin-top: 1px !important;
          }
          .storing-reader-meta span { white-space: nowrap; }
          .storing-ai-card {
            position: relative !important;
            overflow: hidden !important;
            display: flex !important;
            flex-direction: column !important;
            gap: 9px !important;
            margin: 6px 0 0 !important;
            padding: 16px 18px !important;
            border-radius: 11px !important;
            border: 1px solid var(--reader-gold-border) !important;
            background: linear-gradient(135deg, var(--reader-ai-start), var(--reader-ai-end)) !important;
            box-shadow: 0 8px 26px \(Self.rgbaString(palette.accentGold, alpha: 0.075)) !important;
          }
          .storing-ai-card::before {
            content: "";
            position: absolute;
            top: 0;
            left: 8%;
            right: 8%;
            height: 1px;
            background: linear-gradient(90deg, transparent, var(--reader-gold-shimmer), transparent);
          }
          .storing-ai-watermark {
            position: absolute !important;
            right: -18px !important;
            top: -24px !important;
            width: 132px !important;
            height: 132px !important;
            color: var(--reader-gold) !important;
            opacity: 0.08 !important;
            pointer-events: none !important;
          }
          .storing-ai-head {
            position: relative !important;
            z-index: 1 !important;
            display: flex !important;
            align-items: center !important;
            justify-content: space-between !important;
            gap: 10px !important;
          }
          .storing-ai-title {
            font-size: 12.5px !important;
            font-weight: 600 !important;
            color: var(--reader-gold) !important;
            letter-spacing: 0.02em !important;
          }
          .storing-ai-link {
            font-size: 12px !important;
            font-weight: 600 !important;
            color: var(--reader-gold) !important;
            text-decoration: none !important;
            padding: 2px 4px !important;
            border-radius: 4px !important;
          }
          .storing-ai-link:hover { text-decoration: underline !important; }
          .storing-ai-link.is-muted {
            color: var(--reader-ink-muted) !important;
            font-weight: 500 !important;
          }
          .storing-ai-summary {
            position: relative !important;
            z-index: 1 !important;
            margin: 0 !important;
            font-size: 13.5px !important;
            line-height: 1.66 !important;
            color: var(--reader-ink) !important;
          }
          .storing-ai-tags {
            position: relative !important;
            z-index: 1 !important;
            display: flex !important;
            flex-wrap: wrap !important;
            gap: 8px !important;
            font-size: 11.5px !important;
            color: var(--reader-ink-muted) !important;
          }
          .storing-ornament {
            display: flex !important;
            align-items: center !important;
            gap: 12px !important;
            margin: 6px 0 10px !important;
            color: var(--reader-gold) !important;
            opacity: 0.55 !important;
            font-size: 10px !important;
            line-height: 1 !important;
          }
          .storing-ornament::before,
          .storing-ornament::after {
            content: "";
            flex: 1;
            height: 1px;
            background: var(--reader-hairline);
          }
          .storing-cover {
            margin: 20px 0 18px !important;
          }
          .storing-cover img {
            display: block !important;
            width: 100% !important;
            aspect-ratio: 2.35 !important;
            object-fit: cover !important;
            border-radius: 14px !important;
          }
          img {
            max-width: 100% !important;
            height: auto !important;
            cursor: zoom-in !important;
          }
          html[data-storing-reader-theme="dark"] {
            background-color: var(--reader-dark-background) !important;
          }
          html[data-storing-reader-theme="dark"] body {
            background-color: var(--reader-dark-background) !important;
            color: var(--reader-dark-text) !important;
          }
          html[data-storing-reader-theme="dark"] a {
            color: var(--reader-dark-accent);
          }
          ::-webkit-scrollbar { width: 8px; height: 8px; }
          ::-webkit-scrollbar-track { background: transparent; }
          ::-webkit-scrollbar-thumb {
            background-color: rgba(127, 127, 127, 0.38);
            background-clip: content-box;
            border: 2px solid transparent;
            border-radius: 4px;
          }
          html[data-storing-reader-theme="dark"] ::-webkit-scrollbar-thumb {
            background-color: \(Self.rgbaString(palette.inkPrimary, alpha: 0.26));
          }
          html[data-storing-reader-theme="dark"] ::selection {
            background-color: \(Self.rgbaString(palette.accentGold, alpha: 0.35));
          }
        </style>
        """
    }

    private static func hexString(_ color: Color) -> String {
        guard let resolved = NSColor(color).usingColorSpace(.sRGB) else {
            return "#000000"
        }
        return String(
            format: "#%02X%02X%02X",
            Int((resolved.redComponent * 255).rounded()),
            Int((resolved.greenComponent * 255).rounded()),
            Int((resolved.blueComponent * 255).rounded())
        )
    }

    private static func rgbaString(_ color: Color, alpha: Double) -> String {
        guard let resolved = NSColor(color).usingColorSpace(.sRGB) else {
            return "rgba(0, 0, 0, \(alpha))"
        }
        return String(
            format: "rgba(%d, %d, %d, %.2f)",
            Int((resolved.redComponent * 255).rounded()),
            Int((resolved.greenComponent * 255).rounded()),
            Int((resolved.blueComponent * 255).rounded()),
            alpha
        )
    }

    /// 抓到站点的正文样式仍以浅色为主，深色下需要把内联背景和文字统一压到暗色体系。
    static let readerThemeScript = #"""
    (function () {
      var ATTR = 'data-storing-reader-theme';
      var MEDIA_SELECTOR = 'svg, img, video, canvas, picture, iframe, object, embed';
      var BORDER_SPECS = [
        { color: 'border-top-color', width: 'border-top-width' },
        { color: 'border-right-color', width: 'border-right-width' },
        { color: 'border-bottom-color', width: 'border-bottom-width' },
        { color: 'border-left-color', width: 'border-left-width' }
      ];
      var DARK_BACKGROUND_LUMINANCE = 0.0075;
      var MIN_TEXT_CONTRAST = 4.5;
      var entries = new Map();
      var currentMode = null;
      var refreshScheduled = false;

      function parseColor(value) {
        if (!value) return null;
        var match = String(value).match(/^rgba?\(([^)]+)\)$/i);
        if (!match) return null;
        var parts = match[1].split(',');
        if (parts.length < 3) return null;
        var color = {
          r: parseFloat(parts[0]),
          g: parseFloat(parts[1]),
          b: parseFloat(parts[2]),
          a: parts.length > 3 ? parseFloat(parts[3]) : 1
        };
        if (isNaN(color.r) || isNaN(color.g) || isNaN(color.b)) return null;
        if (isNaN(color.a)) color.a = 1;
        return color;
      }

      function channel(value) {
        var v = Math.min(255, Math.max(0, value)) / 255;
        return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
      }

      function luminance(color) {
        return 0.2126 * channel(color.r) + 0.7152 * channel(color.g) + 0.0722 * channel(color.b);
      }

      /** 与正文深色底的对比度，用来判断文字是否还需要提亮。 */
      function contrastOnDark(color) {
        var value = luminance(color);
        var lighter = Math.max(value, DARK_BACKGROUND_LUMINANCE);
        var darker = Math.min(value, DARK_BACKGROUND_LUMINANCE);
        return (lighter + 0.05) / (darker + 0.05);
      }

      function toHsl(color) {
        var r = color.r / 255;
        var g = color.g / 255;
        var b = color.b / 255;
        var max = Math.max(r, g, b);
        var min = Math.min(r, g, b);
        var l = (max + min) / 2;
        var s = 0;
        var h = 0;
        var delta = max - min;
        if (delta > 0) {
          s = l > 0.5 ? delta / (2 - max - min) : delta / (max + min);
          if (max === r) {
            h = ((g - b) / delta + (g < b ? 6 : 0)) / 6;
          } else if (max === g) {
            h = ((b - r) / delta + 2) / 6;
          } else {
            h = ((r - g) / delta + 4) / 6;
          }
        }
        return { h: h, s: s, l: l };
      }

      function fromHsl(hsl, alpha) {
        var h = hsl.h;
        var s = Math.min(1, Math.max(0, hsl.s));
        var l = Math.min(1, Math.max(0, hsl.l));

        function hue(p, q, t) {
          if (t < 0) t += 1;
          if (t > 1) t -= 1;
          if (t < 1 / 6) return p + (q - p) * 6 * t;
          if (t < 1 / 2) return q;
          if (t < 2 / 3) return p + (q - p) * (2 / 3 - t) * 6;
          return p;
        }

        var r = l;
        var g = l;
        var b = l;
        if (s > 0) {
          var q = l < 0.5 ? l * (1 + s) : l + s - l * s;
          var p = 2 * l - q;
          r = hue(p, q, h + 1 / 3);
          g = hue(p, q, h);
          b = hue(p, q, h - 1 / 3);
        }

        var safeAlpha = Math.round(Math.min(1, Math.max(0, alpha)) * 100) / 100;
        return 'rgba(' + Math.round(r * 255) + ', ' + Math.round(g * 255) + ', ' + Math.round(b * 255) + ', ' + safeAlpha + ')';
      }

      function surfaceValue(color) {
        if (!color) return null;
        if (color.a < 0.15) return null;
        if (luminance(color) <= 0.55) return null;
        var hsl = toHsl(color);
        hsl.l = Math.min(0.30, 0.072 + (1 - hsl.l) * 0.24);
        hsl.s = Math.min(hsl.s, 0.30);
        return fromHsl(hsl, color.a);
      }

      function textValue(color) {
        if (!color) return null;
        if (color.a < 0.15) return null;
        if (contrastOnDark(color) >= MIN_TEXT_CONTRAST) return null;
        var hsl = toHsl(color);
        hsl.l = Math.max(0.62, 0.90 - hsl.l * 0.55);
        hsl.s = Math.min(hsl.s, 0.42);
        return fromHsl(hsl, color.a);
      }

      function borderValue(color) {
        if (!color) return null;
        if (color.a < 0.15) return null;
        var lum = luminance(color);
        var hsl = toHsl(color);
        if (lum > 0.55) {
          hsl.l = Math.min(0.30, 0.16 + (1 - hsl.l) * 0.16);
        } else if (lum < 0.35) {
          hsl.l = Math.max(0.34, 0.52 - hsl.l * 0.4);
        } else {
          return null;
        }
        hsl.s = Math.min(hsl.s, 0.28);
        return fromHsl(hsl, Math.max(color.a, 0.5));
      }

      function remember(element, property) {
        var record = entries.get(element);
        if (!record) {
          record = {};
          entries.set(element, record);
        }
        if (!record[property]) {
          record[property] = {
            value: element.style.getPropertyValue(property),
            priority: element.style.getPropertyPriority(property)
          };
        }
      }

      function apply(element, property, value) {
        if (!value) return;
        remember(element, property);
        element.style.setProperty(property, value, 'important');
      }

      function restore() {
        entries.forEach(function (record, element) {
          Object.keys(record).forEach(function (property) {
            var original = record[property];
            if (original.value) {
              element.style.setProperty(property, original.value, original.priority);
            } else {
              element.style.removeProperty(property);
            }
          });
        });
        entries.clear();
      }

      /// 这些标签即使没有内联样式也可能承载浅色底 / 深色字，必须纳入主题换算。
      /// 代码块相关的字体、缩进、空白保留与 innerHTML 永不改动；只按对比度
      /// 需要调整文字色 / 背景色 / 边框色。
      var THEME_TAGS = {
        BODY: 1, MAIN: 1, ARTICLE: 1, SECTION: 1, DIV: 1, HEADER: 1, FOOTER: 1,
        ASIDE: 1, NAV: 1, TABLE: 1, THEAD: 1, TBODY: 1, TFOOT: 1, TR: 1, TD: 1,
        TH: 1, BLOCKQUOTE: 1, FIGURE: 1, FIGCAPTION: 1, UL: 1, OL: 1, LI: 1,
        DL: 1, DT: 1, DD: 1, P: 1, SPAN: 1, H1: 1, H2: 1, H3: 1, H4: 1, H5: 1,
        H6: 1, PRE: 1, CODE: 1, KBD: 1, SAMP: 1, A: 1, STRONG: 1, EM: 1, B: 1,
        I: 1, U: 1, S: 1, MARK: 1, SMALL: 1, SUB: 1, SUP: 1, HR: 1, FONT: 1,
        CENTER: 1, DETAILS: 1, SUMMARY: 1
      };
      var SKIP_TAGS = { SCRIPT: 1, STYLE: 1, NOSCRIPT: 1, HEAD: 1, META: 1, LINK: 1, TITLE: 1 };
      var writing = false;

      function isThemeCandidate(element) {
        var tag = element.tagName;
        if (SKIP_TAGS[tag]) return false;
        if (element.hasAttribute('style')
            || element.hasAttribute('bgcolor')
            || element.hasAttribute('color')) {
          return true;
        }
        return THEME_TAGS[tag] === 1;
      }

      function paint() {
        if (currentMode !== 'dark' || !document.body) return;
        var elements = document.body.querySelectorAll('*');

        // 第一遍：只读。一次性收集所有需要换算的元素及其计算样式，
        // 避免 getComputedStyle 读与 style 写交错触发 O(N) 同步重排。
        var reads = [];
        for (var index = 0; index < elements.length; index += 1) {
          var element = elements[index];
          if (element.closest(MEDIA_SELECTOR)) continue;
          if (!isThemeCandidate(element)) continue;
          var computed = window.getComputedStyle(element);
          var borders = [];
          for (var spec = 0; spec < BORDER_SPECS.length; spec += 1) {
            borders.push(
              computed.getPropertyValue(BORDER_SPECS[spec].width) === '0px'
                ? null
                : computed.getPropertyValue(BORDER_SPECS[spec].color)
            );
          }
          reads.push({
            element: element,
            background: computed.backgroundColor,
            text: computed.color,
            borders: borders
          });
        }
        if (reads.length === 0) return;

        // 第二遍：只写。此时不再读取任何布局信息，浏览器只在末尾统一重排一次。
        writing = true;
        for (var readIndex = 0; readIndex < reads.length; readIndex += 1) {
          var item = reads[readIndex];
          apply(item.element, 'background-color', surfaceValue(parseColor(item.background)));
          apply(item.element, 'color', textValue(parseColor(item.text)));
          for (var border = 0; border < BORDER_SPECS.length; border += 1) {
            apply(
              item.element,
              BORDER_SPECS[border].color,
              borderValue(parseColor(item.borders[border]))
            );
          }
        }
        writing = false;
      }

      function schedule() {
        // 主题脚本自身写 style 不属于 childList 变更；若仍有观察回调在写入期间到达，
        // 直接丢弃，避免自我触发形成刷新循环。
        if (refreshScheduled || writing) return;
        refreshScheduled = true;
        window.requestAnimationFrame(function () {
          refreshScheduled = false;
          paint();
        });
      }

      function setMode(mode) {
        var next = mode === 'dark' ? 'dark' : 'light';
        if (currentMode === next) return;
        currentMode = next;
        restore();
        document.documentElement.setAttribute(ATTR, next);
        if (next === 'dark') schedule();
      }

      window.__storingReaderTheme = {
        set: setMode,
        refresh: schedule,
        current: function () { return currentMode; }
      };

      function boot() {
        var initial = document.documentElement.getAttribute(ATTR) === 'dark' ? 'dark' : 'light';
        currentMode = null;
        setMode(initial);
        window.setTimeout(schedule, 120);
        window.addEventListener('load', schedule);
        // 懒加载或脚本追加的正文片段也要跟上主题，这里只监听节点增删。
        if (window.MutationObserver && document.body) {
          new window.MutationObserver(schedule).observe(document.body, {
            childList: true,
            subtree: true
          });
        }
      }

      if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', boot);
      } else {
        boot();
      }
    })();
    """#

    /// 兼容旧版服务端缓存的微信正文：
    /// 1. 把懒加载图片的 data-src 补成真实 src，避免只剩 alt 占位；
    /// 2. 如果正文内已有同组图片，移除服务端曾追加到文末的重复图集；
    /// 3. 非封面图改为懒加载，减少长文首次打开时的并发图片请求。
    static let imageSelectionScript = """
    (function () {
      const normalizeImages = () => {
        const images = Array.from(document.querySelectorAll('img'));
        for (const image of images) {
          const source = image.dataset.src
            || image.dataset.original
            || image.dataset.lazySrc
            || image.dataset.url;
          if (!image.getAttribute('src') && source) {
            image.setAttribute('src', source);
          }
          if (!image.closest('.storing-cover') && !image.closest('.wechat-picture-article')) {
            image.setAttribute('loading', 'lazy');
            image.setAttribute('decoding', 'async');
          }
        }

        const gallery = document.querySelector('section.wechat-picture-article');
        if (!gallery) return;
        const inlineImages = Array.from(document.querySelectorAll('img')).filter(
          (image) => !image.closest('.wechat-picture-article')
        );
        const galleryImages = Array.from(gallery.querySelectorAll('img'));
        if (inlineImages.length > 0 && galleryImages.length <= inlineImages.length) {
          gallery.remove();
        }
      };

      if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', normalizeImages, { once: true });
      } else {
        normalizeImages();
      }
    })();

    document.addEventListener('click', (event) => {
      const image = event.target.closest('img');
      if (!image) return;
      event.preventDefault();
      event.stopPropagation();
      window.webkit?.messageHandlers?.readerImage?.postMessage({
        src: image.currentSrc || image.src || ''
      });
    }, true);
    """

    /// 滚动进度上报给原生 2pt 进度条；用 rAF 合并高频滚动事件。
    static let readingProgressScript = """
    (function () {
      var scheduled = false;
      function report() {
        scheduled = false;
        var doc = document.documentElement;
        var max = Math.max(0, doc.scrollHeight - window.innerHeight);
        var offset = window.scrollY || doc.scrollTop || 0;
        var progress = max > 0 ? Math.min(1, Math.max(0, offset / max)) : 0;
        window.webkit?.messageHandlers?.readerProgress?.postMessage({ progress: progress });
      }
      function schedule() {
        if (scheduled) return;
        scheduled = true;
        window.requestAnimationFrame(report);
      }
      window.__storingReaderProgress = { report: report, schedule: schedule };
      window.addEventListener('scroll', schedule, { passive: true });
      window.addEventListener('resize', schedule);
      window.addEventListener('load', schedule);
      window.setTimeout(report, 300);
    })();
    """

    /// 轻量阅读位置：只记录滚动偏移和比例，恢复时用 `scrollTo`。
    /// 不再使用 `interactionState`，避免 WebKit 在恢复时用原文 URL 发起主帧导航。
    static let readingPositionScript = """
    (function () {
      var timer = null;

      function snapshot() {
        var doc = document.documentElement;
        var max = Math.max(0, doc.scrollHeight - window.innerHeight);
        var offset = window.scrollY || doc.scrollTop || 0;
        return {
          scrollY: offset,
          scrollRatio: max > 0 ? Math.min(1, Math.max(0, offset / max)) : 0
        };
      }

      function report() {
        timer = null;
        window.webkit?.messageHandlers?.readerPosition?.postMessage(snapshot());
      }

      function restore(payload) {
        if (!payload) return;
        var doc = document.documentElement;
        var max = Math.max(0, doc.scrollHeight - window.innerHeight);
        var target = Number(payload.scrollY) || 0;
        var ratio = Number(payload.scrollRatio) || 0;
        // 字体或正文宽度改变后旧像素值可能越界，按保存时的比例兜底。
        if (target > max) target = ratio * max;
        target = Math.max(0, Math.min(max, target));

        // 首次恢复发生在图片尚未加载完时，第二次调用只在用户还没滚动时补位。
        var current = window.scrollY || doc.scrollTop || 0;
        if (current > 4 && Math.abs(current - target) > 1) return;

        window.scrollTo(0, target);
        if (window.__storingReaderProgress) {
          window.__storingReaderProgress.report();
        }
      }

      window.__storingReaderPosition = {
        capture: report,
        restore: restore
      };
      window.addEventListener('scroll', function () {
        if (timer) window.clearTimeout(timer);
        timer = window.setTimeout(report, 220);
      }, { passive: true });
    })();
    """

    var dynamicJavaScript: String {
        """
        (function () {
          var root = document.documentElement.style;
          root.setProperty('--reader-font-size', '\(Int(font.pointSize))px');
          root.setProperty('--reader-content-width', '\(contentWidth.cssWidth)');
          root.setProperty('--reader-measure', '\(effectiveMeasure)');
          root.setProperty('--reader-dark-background', '\(Self.hexString(palette.canvasBackground))');
          root.setProperty('--reader-dark-text', '\(Self.hexString(palette.inkPrimary))');
          root.setProperty('--reader-dark-accent', '\(Self.hexString(palette.accentGold))');
          root.setProperty('--reader-canvas', '\(Self.hexString(palette.canvasBackground))');
          root.setProperty('--reader-ink', '\(Self.hexString(palette.inkPrimary))');
          root.setProperty('--reader-ink-secondary', '\(Self.hexString(palette.inkSecondary))');
          root.setProperty('--reader-ink-muted', '\(Self.hexString(palette.inkMuted))');
          root.setProperty('--reader-gold', '\(Self.hexString(palette.accentGold))');
          root.setProperty('--reader-gold-soft', '\(Self.rgbaString(palette.accentGold, alpha: 0.095))');
          root.setProperty('--reader-gold-mark', '\(Self.rgbaString(palette.accentGold, alpha: 0.18))');
          root.setProperty('--reader-gold-border', '\(Self.rgbaString(palette.accentGold, alpha: 0.30))');
          root.setProperty('--reader-gold-shimmer', '\(Self.rgbaString(palette.accentGold, alpha: 0.45))');
          root.setProperty('--reader-jade', '\(Self.hexString(palette.accentJade))');
          root.setProperty('--reader-subtle', '\(Self.rgbaString(palette.inkPrimary, alpha: 0.045))');
          root.setProperty('--reader-hairline', '\(Self.rgbaString(palette.inkPrimary, alpha: 0.08))');
          root.setProperty('--reader-ai-start', '\(Self.rgbaString(palette.accentGold, alpha: 0.10))');
          root.setProperty('--reader-ai-end', '\(Self.rgbaString(palette.accentJade, alpha: 0.04))');
          root.colorScheme = '\(themeName)';
          if (window.__storingReaderTheme) {
            window.__storingReaderTheme.set('\(themeName)');
          }
          if (window.__storingReaderProgress) {
            window.__storingReaderProgress.schedule();
          }
        })();
        """
    }

    static func applying(
        to html: String,
        font: AppFontPreference,
        contentWidth: ReaderContentWidthPreference,
        measure: ReaderMeasurePreference = .comfortable,
        colorScheme: ColorScheme = .light,
        themeStyle: AppThemeStyle = .classicJade,
        headerHTML: String = ""
    ) -> String {
        Self(
            font: font,
            contentWidth: contentWidth,
            measure: measure,
            colorScheme: colorScheme,
            themeStyle: themeStyle
        ).applying(to: html, headerHTML: headerHTML)
    }

    func applying(to html: String, headerHTML: String = "") -> String {
        let head = themeBootstrapScript
            + css
            + "<script>\(Self.readerThemeScript)</script>"
            + "<script>\(Self.imageSelectionScript)</script>"
            + "<script>\(Self.readingProgressScript)</script>"
            + "<script>\(Self.readingPositionScript)</script>"

        let styled: String
        if html.localizedCaseInsensitiveContains("</head>") {
            styled = html.replacingOccurrences(
                of: "</head>",
                with: "\(head)</head>",
                options: .caseInsensitive,
                range: html.range(of: "</head>", options: .caseInsensitive)
            )
        } else {
            styled = "<!doctype html><html><head>\(head)</head><body>\(html)</body></html>"
        }

        guard !headerHTML.isEmpty else { return styled }
        return Self.insertingHeader(headerHTML, intoBodyOf: styled)
    }

    static func insertingHeader(_ headerHTML: String, intoBodyOf html: String) -> String {
        guard
            let bodyRange = html.range(of: "<body", options: .caseInsensitive),
            let openEnd = html[bodyRange.lowerBound...].firstIndex(of: ">")
        else {
            return html
        }
        let bodyInsertionIndex = html.index(after: openEnd)

        // 封面图由 `ReaderModel` 注入在 <body> 之后；标题头必须排在封面之后，
        // 才能保证文章详情页最上方是封面图，而不是把封面挤到摘要与分割线之下。
        var insertionIndex = bodyInsertionIndex
        let afterBody = html[bodyInsertionIndex...]
        let leadingWhitespace = afterBody.prefix { $0.isWhitespace }
        let candidateStart = afterBody.index(
            afterBody.startIndex,
            offsetBy: leadingWhitespace.count
        )
        if
            candidateStart < html.endIndex,
            html.range(
                of: "<figure class=\"storing-cover\"",
                options: [.caseInsensitive, .anchored],
                range: candidateStart..<html.endIndex
            ) != nil,
            let figureEnd = html.range(
                of: "</figure>",
                options: .caseInsensitive,
                range: candidateStart..<html.endIndex
            )
        {
            insertionIndex = figureEnd.upperBound
        }

        return String(html[..<insertionIndex])
            + headerHTML
            + String(html[insertionIndex...])
    }

    /// 在解析阶段就写入主题，避免深色模式下先闪一帧白底。
    private var themeBootstrapScript: String {
        "<script>document.documentElement.setAttribute('data-storing-reader-theme', '\(themeName)');</script>"
    }
}

@MainActor
final class ReaderWebViewCoordinator: NSObject, WKNavigationDelegate {
    private var onReadingStateChange: @MainActor (Data, String) -> Void
    private var onImageSelected: @MainActor (URL) -> Void
    private var onProgressChange: @MainActor (Double) -> Void
    private var onDeepAnalysisRequest: @MainActor () -> Void
    private var onContentReady: @MainActor () -> Void
    weak var webView: ReaderWKWebView?

    init(
        onReadingStateChange: @escaping @MainActor (Data, String) -> Void,
        onImageSelected: @escaping @MainActor (URL) -> Void,
        onProgressChange: @escaping @MainActor (Double) -> Void = { _ in },
        onDeepAnalysisRequest: @escaping @MainActor () -> Void = {},
        onContentReady: @escaping @MainActor () -> Void = {}
    ) {
        self.onReadingStateChange = onReadingStateChange
        self.onImageSelected = onImageSelected
        self.onProgressChange = onProgressChange
        self.onDeepAnalysisRequest = onDeepAnalysisRequest
        self.onContentReady = onContentReady
    }

    func updateCallbacks(
        onReadingStateChange: @escaping @MainActor (Data, String) -> Void,
        onImageSelected: @escaping @MainActor (URL) -> Void,
        onProgressChange: @escaping @MainActor (Double) -> Void,
        onDeepAnalysisRequest: @escaping @MainActor () -> Void,
        onContentReady: @escaping @MainActor () -> Void
    ) {
        self.onReadingStateChange = onReadingStateChange
        self.onImageSelected = onImageSelected
        self.onProgressChange = onProgressChange
        self.onDeepAnalysisRequest = onDeepAnalysisRequest
        self.onContentReady = onContentReady
    }

    func handleReadingState(_ state: Data, token: String) {
        onReadingStateChange(state, token)
    }

    func didUpdateReadingPosition(scrollY: Double, scrollRatio: Double) {
        // 新文档正在加载时，旧文档可能还有迟到的滚动消息；
        // 此时 loadedToken 已经切到新文章，不能把旧位置写给新文章。
        guard let webView, !webView.isServerHTMLLoading else { return }
        let position = ReaderScrollPosition(
            scrollY: scrollY,
            scrollRatio: scrollRatio
        )
        guard let data = position.encoded() else { return }
        onReadingStateChange(data, webView.loadedToken)
    }

    func didSelectImage(source: String?) {
        guard
            let source,
            let url = URL(string: source),
            ["http", "https", "data"].contains(url.scheme?.lowercased() ?? "")
        else { return }

        onImageSelected(url)
    }

    func didUpdateProgress(_ progress: Double) {
        onProgressChange(min(1, max(0, progress)))
    }

    func requestDeepAnalysis() {
        onDeepAnalysisRequest()
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
    ) {
        let url = navigationAction.request.url

        if url?.scheme?.lowercased() == "qiankunjie",
           url?.host?.lowercased() == "deep-analysis" {
            requestDeepAnalysis()
            decisionHandler(.cancel)
            return
        }

        if navigationAction.targetFrame?.isMainFrame != true {
            if let url, ReaderNavigationPolicy.isSupportedResourceURL(url) {
                decisionHandler(.allow)
            } else {
                decisionHandler(.cancel)
            }
            return
        }

        switch Self.mainNavigationAction(
            url: url,
            isServerHTMLLoading: (webView as? ReaderWKWebView)?.isServerHTMLLoading == true,
            navigationType: navigationAction.navigationType
        ) {        case .allow:
            decisionHandler(.allow)
        case .openExternally(let url):
            NSWorkspace.shared.open(url)
            decisionHandler(.cancel)
        case .block:
            decisionHandler(.cancel)
        }
    }

    static func mainNavigationAction(
        url: URL?,
        isServerHTMLLoading: Bool,
        navigationType: WKNavigationType
    ) -> ReaderMainNavigationAction {
        if isServerHTMLLoading {
            return .allow
        }

        guard let url else {
            return .block
        }

        // 只有用户真正点击链接才允许离开阅读器。恢复会话、meta refresh、
        // 前进后退等隐式主帧导航一律拦下，避免无端弹起外部浏览器。
        guard navigationType == .linkActivated else {
            return .block
        }

        switch ReaderNavigationPolicy.decision(for: url) {
        case .openExternally:
            return .openExternally(url)
        case .load, .block:
            return .block
        }
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        guard navigationAction.navigationType == .linkActivated else {
            return nil
        }
        if let url = navigationAction.request.url {
            if ReaderNavigationPolicy.decision(for: url) == .openExternally {
                NSWorkspace.shared.open(url)
            }
        }
        return nil
    }

    func webView(
        _ webView: WKWebView,
        didFinish navigation: WKNavigation!
    ) {
        guard let readerWebView = webView as? ReaderWKWebView else {
            return
        }
        // 只有当前这次服务端正文加载的完成回调才能收尾；连续切换文章时，
        // 旧加载的 didFinish 不能复位新加载的状态。
        guard readerWebView.consumeServerNavigation(navigation) else {
            return
        }
        readerWebView.completeServerDocumentLoad()
        onContentReady()
    }

    func webView(
        _ webView: WKWebView,
        didFail navigation: WKNavigation!,
        withError error: any Error
    ) {
        (webView as? ReaderWKWebView)?.consumeServerNavigation(navigation)
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: any Error
    ) {
        (webView as? ReaderWKWebView)?.consumeServerNavigation(navigation)
    }
}

@MainActor
final class ReaderImageMessageHandler: NSObject, WKScriptMessageHandler {
    private weak var delegate: ReaderWebViewCoordinator?

    init(delegate: ReaderWebViewCoordinator) {
        self.delegate = delegate
    }

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        guard message.name == "readerImage" else { return }

        let source = (message.body as? [String: Any])?["src"] as? String
        delegate?.didSelectImage(source: source)
    }
}

@MainActor
final class ReaderProgressMessageHandler: NSObject, WKScriptMessageHandler {
    private weak var delegate: ReaderWebViewCoordinator?

    init(delegate: ReaderWebViewCoordinator) {
        self.delegate = delegate
    }

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        guard message.name == "readerProgress" else { return }

        let progress = (message.body as? [String: Any])?["progress"] as? Double
        delegate?.didUpdateProgress(progress ?? 0)
    }
}

@MainActor
final class ReaderPositionMessageHandler: NSObject, WKScriptMessageHandler {
    private weak var delegate: ReaderWebViewCoordinator?

    init(delegate: ReaderWebViewCoordinator) {
        self.delegate = delegate
    }

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        guard message.name == "readerPosition",
              let body = message.body as? [String: Any]
        else { return }

        let scrollY = (body["scrollY"] as? NSNumber)?.doubleValue ?? 0
        let scrollRatio = (body["scrollRatio"] as? NSNumber)?.doubleValue ?? 0
        delegate?.didUpdateReadingPosition(
            scrollY: scrollY,
            scrollRatio: scrollRatio
        )
    }
}

enum ReaderMainNavigationAction: Equatable {
    case allow
    case openExternally(URL)
    case block
}

@MainActor
final class ReaderWKWebView: WKWebView {
    var loadedToken = ""
    var loadedHeaderHTML = ""
    /// `loadHTMLString` 返回的当前服务端正文导航；用实例而不是裸布尔，
    /// 连续加载时旧导航的 didFinish 就不会提前清掉新加载的状态。
    private(set) var activeServerNavigation: WKNavigation?
    /// `loadHTMLString` 极少返回 nil；留一个兜底标记，避免初始文档被导航策略拦截。
    private var isAwaitingServerDocumentLoad = false
    var isServerHTMLLoading: Bool {
        activeServerNavigation != nil || isAwaitingServerDocumentLoad
    }
    var pendingReadingState: Data?
    private var pendingDisplayStyle: ReaderContentStyle?
    private var appliedStyleToken = ""
    var onReadingStateChange: ((Data, String) -> Void)?
    private var readingPositionRestoreTask: Task<Void, Never>?

    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: NSView.noIntrinsicMetric)
    }

    func loadServerHTML(
        _ html: String,
        baseURL: URL?,
        token: String,
        savedState: Data?,
        headerHTML: String = ""
    ) {
        loadServerHTML(
            html,
            baseURL: baseURL,
            token: token,
            savedState: savedState,
            displayStyle: ReaderContentStyle(
                font: .standard,
                contentWidth: .normal
            ),
            headerHTML: headerHTML
        )
    }

    func loadServerHTML(
        _ html: String,
        baseURL: URL?,
        token: String,
        savedState: Data?,
        displayStyle: ReaderContentStyle,
        headerHTML: String = ""
    ) {
        loadedToken = token
        loadedHeaderHTML = headerHTML
        pendingReadingState = savedState
        pendingDisplayStyle = displayStyle
        cancelPendingReadingPositionRestore()
        isAwaitingServerDocumentLoad = true
        activeServerNavigation = loadHTMLString(
            displayStyle.applying(to: html, headerHTML: headerHTML),
            baseURL: baseURL
        )
    }

    func apply(_ displayStyle: ReaderContentStyle) {
        if pendingDisplayStyle != nil {
            pendingDisplayStyle = displayStyle
        }
        guard appliedStyleToken != displayStyle.token else { return }

        appliedStyleToken = displayStyle.token
        evaluateJavaScript(displayStyle.dynamicJavaScript)
    }

    /// 仅为头部变化做原位 DOM 替换，避免整篇正文重新加载。
    /// 初次注入时头部为空或 DOM 中不存在锚点时返回 false，由调用方回退为整页加载。
    func updateHeaderHTML(
        _ headerHTML: String,
        completion: @escaping @MainActor (Bool) -> Void
    ) {
        guard !loadedHeaderHTML.isEmpty, !headerHTML.isEmpty else {
            completion(false)
            return
        }
        let literal = Self.javaScriptStringLiteral(headerHTML)
        let token = loadedToken
        evaluateJavaScript(
            """
            (function () {
              var node = document.querySelector('.storing-reader-header');
              if (!node) return false;
              var template = document.createElement('template');
              template.innerHTML = \(literal);
              var next = template.content.firstElementChild;
              if (!next) return false;
              node.replaceWith(next);
              return true;
            })();
            """
        ) { [weak self] result, _ in
            guard let self, self.loadedToken == token else { return }
            let success = (result as? Bool) == true
            if success {
                self.loadedHeaderHTML = headerHTML
            }
            completion(success)
        }
    }

    private static func javaScriptStringLiteral(_ value: String) -> String {
        guard
            let data = try? JSONEncoder().encode(value),
            let literal = String(data: data, encoding: .utf8)
        else {
            return "''"
        }
        return literal
    }

    func applyPendingDisplayStyle() {
        guard let displayStyle = pendingDisplayStyle else { return }

        pendingDisplayStyle = nil
        appliedStyleToken = displayStyle.token
        evaluateJavaScript(displayStyle.dynamicJavaScript)
    }

    /// 完成当前服务端文档：清空加载态、应用待处理样式并恢复滚动位置。
    /// 即使没有保存过阅读位置也会走到这里，首读正文外链因此能正常离开阅读器。
    func completeServerDocumentLoad() {
        applyPendingDisplayStyle()
        restoreReadingPosition()
    }

    /// 校验 `navigation` 是否是当前这次服务端加载；匹配时清零加载态。
    @discardableResult
    func consumeServerNavigation(_ navigation: WKNavigation?) -> Bool {
        if let activeServerNavigation {
            guard navigation === activeServerNavigation else { return false }
        } else if !isAwaitingServerDocumentLoad {
            return false
        }

        activeServerNavigation = nil
        isAwaitingServerDocumentLoad = false
        return true
    }

    func restoreReadingPosition() {
        guard let data = pendingReadingState else { return }
        pendingReadingState = nil
        // 旧版本缓存的是 interactionState 二进制，读不懂就直接忽略。
        guard let position = ReaderScrollPosition.decode(from: data) else { return }

        let expectedToken = loadedToken
        let payload = """
        {scrollY: \(position.scrollY), scrollRatio: \(position.scrollRatio)}
        """
        evaluateJavaScript(
            "window.__storingReaderPosition && window.__storingReaderPosition.restore(\(payload))"
        )
        // 图片往往在 didFinish 之后才撑开高度；再补一次恢复，仅在用户尚未滚动时生效。
        // 切文或重新加载时必须取消旧任务，且醒来后校验 token，避免把旧位置写进新文章。
        cancelPendingReadingPositionRestore()
        readingPositionRestoreTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(350))
            guard let self, !Task.isCancelled, self.loadedToken == expectedToken else {
                return
            }
            _ = try? await self.evaluateJavaScript(
                "window.__storingReaderPosition && window.__storingReaderPosition.restore(\(payload))"
            )
        }
    }

    func cancelPendingReadingPositionRestore() {
        readingPositionRestoreTask?.cancel()
        readingPositionRestoreTask = nil
    }
}

extension ReaderNavigationPolicy {
    static func isSupportedResourceURL(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased() else {
            return false
        }
        return scheme == "http" || scheme == "https"
    }
}
