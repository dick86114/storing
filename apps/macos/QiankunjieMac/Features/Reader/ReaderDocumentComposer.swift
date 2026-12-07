import Foundation
import QiankunjieCore

/// 阅读器单滚动文档的头部与 AI 金箔提要卡。
///
/// 正文滚动、阅读位置和图片预览仍由 WKWebView 承载；把标题、元信息和摘要
/// 作为 HTML 注入同一篇文档，避免原生头部与 WebView 各自滚动。
enum ReaderDocumentComposer {
    struct Header: Equatable {
        var title: String
        var source: String?
        var author: String?
        var publishTime: Date?
        var category: String?
        var readingMinutes: Int?
        var aiSummary: String?
        var aiStatus: String?
        var aiTags: [String] = []
        var deepAnalysisTitle: String?
        var deepAnalysisURL: String?
        var showsWatermark: Bool = true
    }

    static let deepAnalysisLink = "qiankunjie://deep-analysis"

    static func headerHTML(_ header: Header) -> String {
        var lines: [String] = []
        lines.append("<header class=\"storing-reader-header\">")
        lines.append("<div class=\"storing-reader-eyebrow\">乾坤戒 · 秘境手札</div>")
        lines.append("<h1 class=\"storing-reader-title\">\(escape(header.title))</h1>")

        let meta = metaItems(header)
        if !meta.isEmpty {
            lines.append("<div class=\"storing-reader-meta\">")
            lines.append(contentsOf: meta.map { "<span>\(escape($0))</span>" })
            lines.append("</div>")
        }

        if let aiHTML = aiCardHTML(header) {
            lines.append(aiHTML)
        }

        lines.append(ornamentHTML)
        lines.append("</header>")
        return lines.joined(separator: "\n")
    }

    static func aiCardHTML(_ header: Header) -> String? {
        let summary = header.aiSummary?.trimmingCharacters(in: .whitespacesAndNewlines)
        let tags = header.aiTags
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let status = header.aiStatus

        let bodyText: String?
        switch status {
        case "queued", "running":
            bodyText = "AI 正在提炼这篇长文，完成后会自动更新摘要。"
        case "failed":
            bodyText = "AI 摘要生成失败，可以在右上角更多菜单里重新生成。"
        default:
            bodyText = summary?.isEmpty == false ? summary : nil
        }

        guard bodyText != nil || !tags.isEmpty || header.deepAnalysisTitle != nil else {
            return nil
        }

        var lines: [String] = []
        lines.append("<section class=\"storing-ai-card\">")
        if header.showsWatermark {
            lines.append(watermarkHTML)
        }
        lines.append("<div class=\"storing-ai-head\">")
        lines.append("<div class=\"storing-ai-title\">✦ AI 洞察提要</div>")
        if let title = header.deepAnalysisTitle {
            if let url = header.deepAnalysisURL {
                lines.append("<a class=\"storing-ai-link\" href=\"\(escapeAttribute(url))\">\(escape(title))</a>")
            } else {
                lines.append("<span class=\"storing-ai-link is-muted\">\(escape(title))</span>")
            }
        }
        lines.append("</div>")

        if let bodyText {
            lines.append("<p class=\"storing-ai-summary\">\(escape(bodyText))</p>")
        }

        if !tags.isEmpty {
            lines.append("<div class=\"storing-ai-tags\">")
            lines.append(contentsOf: tags.map { "<span>#\(escape($0))</span>" })
            lines.append("</div>")
        }
        lines.append("</section>")
        return lines.joined(separator: "\n")
    }

    static func mergedSourceAndAuthor(source: String?, author: String?) -> [String] {
        let cleanedSource = clean(source)?.decodingHTMLEntities
        let cleanedAuthor = clean(author)?.decodingHTMLEntities

        switch (cleanedSource, cleanedAuthor) {
        case (nil, nil):
            return []
        case let (source?, nil):
            return [source]
        case let (nil, author?):
            return [author]
        case let (source?, author?):
            let sourceKey = normalizedMetaComparisonKey(source)
            let authorKey = normalizedMetaComparisonKey(author)
            if sourceKey == authorKey {
                return [source.count >= author.count ? source : author]
            }
            if sourceKey.contains(authorKey) {
                return [source]
            }
            if authorKey.contains(sourceKey) {
                return [author]
            }
            return [source, author]
        }
    }

    private static func normalizedMetaComparisonKey(_ value: String) -> String {
        value
            .folding(
                options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                locale: Locale(identifier: "zh_Hans_CN")
            )
            .components(separatedBy: .whitespacesAndNewlines)
            .joined()
    }

    private static func metaItems(_ header: Header) -> [String] {
        var items = mergedSourceAndAuthor(source: header.source, author: header.author)
        if let category = clean(header.category)?.decodingHTMLEntities { items.append(category) }
        if let publishTime = header.publishTime {
            items.append(publishTime.formatted(date: .abbreviated, time: .omitted))
        }
        if let minutes = header.readingMinutes {
            items.append("约 \(max(1, minutes)) 分钟")
        }
        return items
    }

    private static func clean(_ value: String?) -> String? {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed?.isEmpty == false ? trimmed : nil
    }

    static func readingMinutes(html: String) -> Int? {
        let stripped = html
            .replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !stripped.isEmpty else { return nil }
        return max(1, Int(ceil(Double(stripped.count) / 400)))
    }

    private static let ornamentHTML = """
    <div class="storing-ornament" aria-hidden="true"><span>✦</span></div>
    """

    /// 8% 不透明度的星盘暗纹，只由“AI 金箔星盘暗纹与微光”开关控制。
    private static let watermarkHTML = """
    <svg class="storing-ai-watermark" viewBox="0 0 120 120" aria-hidden="true">
      <g fill="none" stroke="currentColor" stroke-width="0.7">
        <circle cx="60" cy="60" r="52"/>
        <circle cx="60" cy="60" r="40" stroke-dasharray="2 4"/>
        <circle cx="60" cy="60" r="24"/>
        <path d="M60 4v112M4 60h112M20 20l80 80M100 20l-80 80"/>
      </g>
      <path d="M60 30l5 25 25 5-25 5-5 25-5-25-25-5 25-5z" fill="currentColor"/>
    </svg>
    """

    static func escape(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&#39;")
    }

    private static func escapeAttribute(_ text: String) -> String {
        escape(text)
    }
}
