import Foundation
import Testing
@testable import QiankunjieMac

struct ReaderDocumentComposerTests {
    @Test func 头部注入标题元信息与金箔提要卡() {
        let html = ReaderDocumentComposer.headerHTML(
            .init(
                title: "标题 <危险> & 符号",
                source: "微信",
                author: "作者",
                publishTime: nil,
                category: "技术",
                readingMinutes: 3,
                aiSummary: "一段摘要",
                aiStatus: "succeeded",
                aiTags: ["macOS", "阅读"],
                deepAnalysisTitle: "查看完整深度解析 →",
                deepAnalysisURL: ReaderDocumentComposer.deepAnalysisLink,
                showsWatermark: true
            )
        )

        #expect(html.contains("标题 &lt;危险&gt; &amp; 符号"))
        #expect(html.contains("微信"))
        #expect(html.contains("技术"))
        #expect(html.contains("约 3 分钟"))
        #expect(html.contains("一段摘要"))
        #expect(html.contains("#macOS"))
        #expect(html.contains("查看完整深度解析 →"))
        #expect(html.contains("qiankunjie://deep-analysis"))
        #expect(html.contains("storing-ai-card"))
        #expect(html.contains("storing-ai-watermark"))
        #expect(html.contains("storing-ornament"))
        #expect(!html.contains("未公开"))
        #expect(!html.contains("未归档"))
        #expect(!html.contains("未分类"))
        #expect(!html.contains("无标签"))
    }

    @Test func 关闭星盘暗纹时不输出水印() {
        let html = ReaderDocumentComposer.headerHTML(
            .init(
                title: "标题",
                aiSummary: "摘要",
                showsWatermark: false
            )
        )

        #expect(!html.contains("storing-ai-watermark"))
    }

    @Test func 空元信息与空摘要不会渲染空字段或空卡片() {
        let html = ReaderDocumentComposer.headerHTML(.init(title: "只有标题"))

        #expect(html.contains("只有标题"))
        #expect(!html.contains("storing-reader-meta"))
        #expect(!html.contains("storing-ai-card"))
        #expect(!html.contains("无标签"))
        #expect(!html.contains("未分类"))
    }

    @Test func AI运行与失败状态给出非空文案() {
        let running = ReaderDocumentComposer.headerHTML(
            .init(title: "标题", aiStatus: "running")
        )
        let failed = ReaderDocumentComposer.headerHTML(
            .init(title: "标题", aiStatus: "failed")
        )

        #expect(running.contains("AI 正在提炼这篇长文"))
        #expect(failed.contains("AI 摘要生成失败"))
    }

    @Test func 阅读时长按正文字符数估算() {
        let html = "<p>" + String(repeating: "字", count: 900) + "</p>"
        #expect(ReaderDocumentComposer.readingMinutes(html: html) == 3)
        #expect(ReaderDocumentComposer.readingMinutes(html: "") == nil)
    }

    @Test func 来源与作者包含或重复时只保留完整项() {
        #expect(
            ReaderDocumentComposer.mergedSourceAndAuthor(source: "刘小排r", author: "刘小排")
                == ["刘小排r"]
        )
        #expect(
            ReaderDocumentComposer.mergedSourceAndAuthor(source: "OpenAI", author: "openai")
                == ["OpenAI"]
        )
        #expect(
            ReaderDocumentComposer.mergedSourceAndAuthor(source: "少数派", author: "张三")
                == ["少数派", "张三"]
        )

        let html = ReaderDocumentComposer.headerHTML(
            .init(
                title: "Orca & T3",
                source: "刘小排r",
                author: "刘小排",
                category: "AI &amp; 工具"
            )
        )
        #expect(html.contains("<span>刘小排r</span>"))
        #expect(!html.contains("<span>刘小排</span>"))
        #expect(html.contains("<span>AI &amp; 工具</span>"))
        #expect(!html.contains("&amp;amp;"))
    }
}
