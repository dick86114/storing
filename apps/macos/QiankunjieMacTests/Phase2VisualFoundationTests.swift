import Foundation
import QiankunjieCore
import Testing
@testable import QiankunjieMac

/// Phase 2 视觉重塑的结构回归。SwiftUI 视图树不易单元测试，
/// 用源码断言锁住关键布局与语义，避免后续改动静默回退。
struct Phase2VisualFoundationTests {
    @Test func 侧栏品牌头双环星印与底部工具条() throws {
        let source = try 源码("App/SidebarView.swift")

        #expect(source.contains("BrandAssetName.brandLogo"))
        #expect(!source.contains("QiankunjieSeal"))
        #expect(source.contains("秘境手札"))
        #expect(source.contains("showMomentumRing"))
        #expect(source.contains("今日阅历"))
        #expect(source.contains("连续 \\(streak) 天"))
        // 采集历史与设置已收进账号上拉菜单，不再占用底部独立两行。
        #expect(source.contains("\"采集历史\""))
        #expect(source.contains("\"设置\""))
        #expect(!source.contains("private func footerRow("))
        #expect(!source.contains("sectionHeader(\"系统管理\")"))
        #expect(source.contains("⌘,"))
        #expect(source.contains("palette.semanticError"))
        #expect(source.contains("palette.hairlineStrong"))
        #expect(source.contains("QiankunjieRadius.control"))
        #expect(source.contains("palette.accentSoftPill"))
        #expect(!source.contains("TextField(\"搜索文章\""))

        let scrollEnd = try #require(source.range(of: ".scrollIndicators(.hidden)"))
        let momentum = try #require(source.range(of: "momentumCard"))
        #expect(momentum.lowerBound > scrollEnd.upperBound)
    }

    @Test func 侧栏所有选中态使用统一实心胶囊() throws {
        let source = try 源码("App/SidebarView.swift")
        let archive = try 源码("Features/Categories/SidebarArchiveCategoryGroup.swift")

        #expect(source.contains("enum SidebarSelectionStyle"))
        #expect(source.contains("SidebarSelectionStyle.fill(palette)"))
        #expect(source.contains("SidebarSelectionStyle.foreground(palette)"))
        #expect(!source.contains("palette.elevatedSurface.opacity(0.78)"))
        #expect(archive.contains("SidebarSelectionStyle.fill(palette)"))
        #expect(source.contains("RoundedRectangle(\n                    cornerRadius: QiankunjieRadius.control"))
    }

    @Test func 列表进入高扫读密度并统一选中态() throws {
        let list = try 源码("Features/Library/CompactArticleListView.swift")
        let metrics = try 源码("Features/Library/CompactArticleListLayoutMetrics.swift")

        #expect(metrics.contains("self.rowHeight = 78"))
        #expect(metrics.contains("hasSummary ? 94 : rowHeight"))
        #expect(metrics.contains("self.rowCoverSize = 56"))
        #expect(metrics.contains("QiankunjieRadius.thumbnail"))
        #expect(list.contains("palette.elevatedSurface"))
        #expect(list.contains("palette.hairlineStrong"))
        #expect(list.contains(".frame(width: 2.5)"))
        #expect(list.contains("palette.accentJade"))
        #expect(list.contains("showsUnreadDot"))
        #expect(list.contains("width: 6, height: 6"))
        #expect(list.contains("BrandAssetName.wechatSource"))
        #expect(!list.contains("ArticleCoverFallback"))
    }

    @Test func 列表头部只保留标题计数搜索胶囊与单一排序按钮() throws {
        let source = try 源码("Features/Library/LibraryToolbar.swift")

        #expect(source.contains("private var searchCapsule"))
        #expect(source.contains("Text(\"⌘K\")"))
        #expect(source.contains("private var sortMenu"))
        #expect(source.contains("line.3.horizontal.decrease"))
        #expect(source.contains("Menu(\"来源："))
        #expect(source.contains("Menu(\"分类："))
        #expect(source.contains("Menu(\"列表样式\")"))
    }

    @Test func 阅读器收敛为单工具栏与单滚动文档() throws {
        let reader = try 源码("Features/Reader/ReaderPaneView.swift")
        let toolbar = try 源码("Features/Reader/ReaderToolbar.swift")

        #expect(reader.contains("ReaderToolbar("))
        #expect(reader.contains("ReaderProgressTrackObserver(state: readingProgress)"))
        #expect(reader.contains("headerHTML: documentHeader(article)"))
        #expect(reader.contains("ReaderDocumentComposer.deepAnalysisLink"))
        #expect(!reader.contains("ArticleActionBar("))
        #expect(!reader.contains("未公开"))
        #expect(!reader.contains("未归档"))
        #expect(!reader.contains("无标签"))

        #expect(toolbar.contains("frame(height: 48)"))
        #expect(toolbar.contains("原文阅读"))
        #expect(toolbar.contains("✦ 深度解析"))
        // 阅读快捷键统一由根窗口的快捷键总开关处理，按钮不再各自注册。
        #expect(!toolbar.contains("keyboardShortcut(\"s\""))
        #expect(!toolbar.contains("keyboardShortcut(\"e\""))
        #expect(toolbar.contains("重新抓取正文"))
        #expect(toolbar.contains("ArticleExportMenu("))
        #expect(toolbar.contains("showsTitleInMenu: true"))
        #expect(toolbar.contains("重新生成深度解析"))
        #expect(toolbar.contains("删除深度解析"))
    }

    @Test func 正文注入完整排版与阅读进度通道() throws {
        let source = try 源码("Features/Reader/ReaderWebView.swift")

        #expect(source.contains("readingProgressScript"))
        #expect(source.contains("readerProgress"))
        #expect(source.contains("onProgressChange"))
        #expect(source.contains("line-height: 1.8 !important"))
        #expect(source.contains("blockquote"))
        #expect(source.contains("mark {"))
        #expect(source.contains("--reader-measure"))
        #expect(source.contains("storing-ai-card"))
        #expect(source.contains("insertingHeader"))
    }

    @Test func 深度解析升级为响应式五段炼金图谱() throws {
        let source = try 源码("Features/Reader/DeepAnalysisInspector.swift")

        #expect(source.contains("geometry.size.width >= 960"))
        #expect(source.contains("showsToolbar: Bool = true"))
        #expect(source.contains("核心论证链"))
        #expect(source.contains("立场光谱"))
        #expect(source.contains("多元观点分布"))
        #expect(source.contains("风险与边界提醒"))
        #expect(source.contains("可执行清单"))
        #expect(source.contains("导出到 Obsidian"))
        #expect(source.contains("telemetryGrid"))
        #expect(source.contains("minWidth: min(600"))
        #expect(source.contains("seg-bars") || source.contains("ForEach(0..<10"))
    }

    @Test func 根窗口接通专注模式与阅读设置() throws {
        let source = try 源码("App/RootWindow.swift")
        let app = try 源码("App/QiankunjieApp.swift")

        #expect(source.contains("model.isFocusMode"))
        #expect(app.contains("KeyboardShortcut(\"\\\\\", modifiers: .command)"))
        #expect(source.contains("sidebarVisibility = isEnabled ? .detailOnly : .all"))
        #expect(source.contains("showReadingProgressBar: model.settingsModel.showReadingProgressBar"))
        #expect(source.contains("readerMeasure: model.settingsModel.readerMeasure"))
        #expect(source.contains("onToggleFocus: toggleFocusMode"))
    }

    @Test func 深度解析筛选包含已完成运行中与失败报告() {
        let ready = ArticleCard(
            id: 1,
            deepAnalysis: DeepAnalysisSummary(hasDeepAnalysis: true, status: "succeeded")
        )
        let running = ArticleCard(
            id: 2,
            deepAnalysis: DeepAnalysisSummary(status: "running")
        )
        let failed = ArticleCard(
            id: 3,
            deepAnalysis: DeepAnalysisSummary(status: "failed")
        )
        let plain = ArticleCard(id: 4)

        let filtered = ArticleListContentFilter.deepAnalysis.apply(
            to: [ready, running, failed, plain]
        )

        #expect(filtered.map(\.id) == [1, 2, 3])
        #expect(ArticleListContentFilter.all.apply(to: [ready, plain]).count == 2)
    }

    @Test func 深度解析栏目进入主侧栏且不伪造库视图() {
        #expect(AppDestination.deepAnalysis.title == "深度解析")
        #expect(AppDestination.deepAnalysis.libraryView == nil)
        #expect(AppDestination.sidebarDestinations.contains(.deepAnalysis))
    }

    @Test func 滚动进度与头部计算不再触发整棵阅读器重绘() throws {
        let reader = try 源码("Features/Reader/ReaderPaneView.swift")
        let root = try 源码("App/RootWindow.swift")

        // 进度放入独立可观察盒子，仅进度条订阅。
        #expect(reader.contains("@State private var readingProgress = ReaderProgressState()"))
        #expect(reader.contains("ReaderProgressTrackObserver(state: readingProgress)"))
        // 头部 HTML 按输入 key 记忆化，滚动时不再重跑阅读时长正则。
        #expect(reader.contains("headerCache.header(for: documentHeaderKey(article))"))
        #expect(reader.contains("private func documentHeaderKey"))
        // 专注模式只折叠文章列，不切换视图结构，WKWebView 不被销毁。
        #expect(root.contains("isArticleListVisible: !model.isFocusMode"))
        #expect(!root.contains("if model.isFocusMode {\n                workspaceDetail"))
        // 快速采集展开时单键快捷键不穿透。
        #expect(root.contains("!isQuickCollectPresented"))
    }

    @Test func 采集通知改为事件驱动以避免常驻一秒轮询() throws {
        let service = try 源码("App/CollectNotificationService.swift")

        #expect(service.contains("withObservationTracking"))
        #expect(!service.contains("Task.sleep"))
        #expect(service.contains("waitForModelChange"))
    }

    private func 源码(_ relativePath: String) throws -> String {
        let appsMacOSRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()

        return try String(
            contentsOf: appsMacOSRoot.appendingPathComponent(
                "QiankunjieMac/\(relativePath)"
            ),
            encoding: .utf8
        )
    }
}
