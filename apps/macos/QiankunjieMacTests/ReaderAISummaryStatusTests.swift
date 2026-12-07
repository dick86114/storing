import AppKit
import Foundation
import Testing
@testable import QiankunjieMac

struct ReaderAISummaryStatusTests {
    @Test func 阅读器将AI状态合并进单滚动提要卡() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let reader = try String(
            contentsOf: root.appendingPathComponent("QiankunjieMac/Features/Reader/ReaderPaneView.swift"),
            encoding: .utf8
        )
        let composer = try String(
            contentsOf: root.appendingPathComponent("QiankunjieMac/Features/Reader/ReaderDocumentComposer.swift"),
            encoding: .utf8
        )

        #expect(reader.contains("headerHTML: documentHeader(article)"))
        #expect(reader.contains("aiStatus: article.detail.aiStatus"))
        #expect(composer.contains("AI 正在提炼这篇长文"))
        #expect(composer.contains("AI 摘要生成失败"))
        #expect(composer.contains("重新生成"))
    }

    @Test func 非终态使用标题旁图标且终完成态不显示状态() {
        let queued = ReaderAISummaryStatusPresentation(status: "queued")
        let running = ReaderAISummaryStatusPresentation(status: "running")
        let failed = ReaderAISummaryStatusPresentation(status: "failed")

        #expect(queued?.systemImage == "clock")
        #expect(running?.isRunning == true)
        #expect(failed?.tone == .failed)
        #expect(ReaderAISummaryStatusPresentation(status: "succeeded") == nil)
        #expect(ReaderAISummaryStatusPresentation(status: "not_generated") == nil)
    }

    @Test func AI摘要以可选择的HTML卡片呈现() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let composer = try String(
            contentsOf: root.appendingPathComponent("QiankunjieMac/Features/Reader/ReaderDocumentComposer.swift"),
            encoding: .utf8
        )
        let webView = try String(
            contentsOf: root.appendingPathComponent("QiankunjieMac/Features/Reader/ReaderWebView.swift"),
            encoding: .utf8
        )

        #expect(composer.contains("storing-ai-summary"))
        #expect(webView.contains("user-select: text"))
    }

    @MainActor
    @Test func AI摘要复制清除首尾空白并写入剪贴板() {
        let pasteboard = NSPasteboard(
            name: NSPasteboard.Name("storing.reader.ai-summary.\(UUID().uuidString)")
        )
        defer { pasteboard.clearContents() }

        #expect(ReaderAISummaryClipboard.copy("  这是摘要文本。\n", to: pasteboard))
        #expect(pasteboard.string(forType: .string) == "这是摘要文本。")
    }
}
