import Foundation
import Testing
@testable import QiankunjieMac

/// Phase 3 效率工作流与视觉收口的静态回归。
struct Phase3VisualFoundationTests {
    @Test func 命令浮窗为580pt单行搜索结果并带金色高光() throws {
        let source = try 源码("Features/Search/CommandPaletteOverlay.swift")

        #expect(source.contains(".frame(width: 580, height: cardHeight)"))
        #expect(source.contains("prefix(5)"))
        #expect(source.contains(".lineLimit(1)"))
        #expect(source.contains("palette.accentGold"))
        #expect(source.contains("palette.goldShimmer"))
        #expect(source.contains("CommandPaletteCommand"))
        #expect(source.contains("快捷指令"))
        #expect(source.contains("匹配文章"))
        #expect(source.contains("esc"))
    }

    @Test func 根窗口用命令浮窗替换双栏搜索工作区() throws {
        let root = try 源码("App/RootWindow.swift")
        let app = try 源码("App/QiankunjieApp.swift")

        #expect(root.contains("CommandPaletteOverlay("))
        #expect(root.contains("isCommandPalettePresented"))
        #expect(!root.contains("searchShell"))
        #expect(!root.contains("SearchWorkspaceView"))
        #expect(root.contains("handleLocalKeyEvent"))
        #expect(root.contains("selectAdjacentArticle"))
        #expect(root.contains("qiankunjieToggleFavorite"))
        #expect(app.contains("CommandMenu(\"阅读\")"))
        #expect(app.contains("KeyboardShortcut(\"k\", modifiers: .command)"))
        #expect(app.contains("KeyboardShortcut(\"\\\\\", modifiers: .command)"))
        #expect(app.contains("shortcutSettingsEnabled"))
    }

    @Test func 快速采集统一为490pt并同步主题与采集通道() throws {
        let source = try 源码("Features/Collect/QuickCollectPanel.swift")

        #expect(source.contains("width: 490"))
        #expect(source.contains("QiankunjieTheme("))
        #expect(source.contains("style: settingsModel.themeStyle"))
        #expect(source.contains("settingsModel.resolvedColorScheme"))
        #expect(source.contains("乾坤戒 · 收纳入戒"))
        #expect(source.contains("⌥⌘S"))
        #expect(source.contains("微信专用正文通道"))
        #expect(source.contains("SingleFile 完整镜像"))
        #expect(source.contains("收纳入戒 ↩"))
        #expect(source.contains("剪贴板"))
        #expect(!source.contains("width: 420, height: 420"))
    }

    @Test func 设置页取消嵌套侧栏并提供六项横排标签() throws {
        let settings = try 源码("Features/Settings/SettingsView.swift")
        let appearance = try 源码("Features/Settings/AppearanceSettingsView.swift")

        #expect(!settings.contains("WorkspaceSidebar("))
        #expect(settings.contains("SettingsTool.visibleTools"))
        #expect(settings.contains("frame(maxWidth: 780)"))
        #expect(appearance.contains("ThemePreviewCard"))
        #expect(appearance.contains("AppearanceModeCard"))
        #expect(appearance.contains("跟随 macOS 系统"))
        #expect(appearance.contains("始终浅色"))
        #expect(appearance.contains("始终深色"))
        #expect(appearance.contains("今日阅历"))
        #expect(!appearance.contains("AI 金箔星盘暗纹与微光"))
        #expect(appearance.contains("MiniThreeColumnPreview"))
    }

    @Test func 登录页居中欢迎卡片与金属戒环() throws {
        let source = try 源码("Features/Auth/LoginView.swift")

        #expect(source.contains("VStack(alignment: .center"))
        #expect(source.contains("BrandAssetName.brandLogo"))
        #expect(source.contains("欢迎回到乾坤戒"))
        #expect(source.contains(".frame(width: 420)"))
        #expect(source.contains("palette.accentGold"))
        #expect(!source.contains("VStack(alignment: .leading, spacing: 24)"))
    }

    @Test func 失败详情提供就地重试与时间线日志折叠() throws {
        let detail = try 源码("Features/Collect/CollectFailureDetailView.swift")
        let diagnostics = try 源码("Features/Collect/CollectFailureDiagnostics.swift")

        #expect(detail.contains("一键重试抓取"))
        #expect(detail.contains("复制链接"))
        #expect(detail.contains("timelineBlock"))
        #expect(detail.contains("DisclosureGroup(\"展开脱敏诊断日志\""))
        #expect(detail.contains("palette.semanticError"))
        #expect(detail.contains("durationText"))
        #expect(diagnostics.contains("CollectDiagnosticsStep"))
        #expect(diagnostics.contains("任务结束"))
        #expect(diagnostics.contains("stepPattern"))
    }

    @Test func 采集历史隐藏阅读专用控件() throws {
        let root = try 源码("App/RootWindow.swift")
        let reader = try 源码("Features/Reader/ReaderPaneView.swift")
        let toolbar = try 源码("Features/Reader/ReaderToolbar.swift")

        #expect(root.contains("isCollectHistoryContext: model.destination == .collectHistory"))
        #expect(reader.contains("showsReadingControls: !isCollectHistoryContext"))
        #expect(toolbar.contains("if showsReadingControls"))
    }

    @Test func 全仓不再存在绕过Token的硬编码圆角() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("QiankunjieMac")

        let files = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: nil
        )?
            .compactMap { $0 as? URL }
            .filter { $0.pathExtension == "swift" } ?? []

        let pattern = try NSRegularExpression(pattern: #"cornerRadius:\s*[0-9.]+"#)
        var offenders: [String] = []
        for file in files {
            guard let text = try? String(contentsOf: file, encoding: .utf8) else { continue }
            if pattern.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil {
                offenders.append(file.lastPathComponent)
            }
        }
        #expect(offenders.isEmpty, "硬编码圆角：\(offenders.joined(separator: ", "))")
    }

    @Test func 品牌戒印保持矢量且菜单栏图标恢复原版模板位图() throws {
        let appsMacOSRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let assets = appsMacOSRoot
            .appendingPathComponent("QiankunjieMac/Resources/Assets.xcassets")
        let menuIconDirectory = assets.appendingPathComponent("MenuBarCollectIcon.imageset")

        let mark = try String(
            contentsOf: assets.appendingPathComponent("QiankunjieMark.imageset/qiankunjie_mark.svg"),
            encoding: .utf8
        )
        let menuContents = try String(
            contentsOf: menuIconDirectory.appendingPathComponent("Contents.json"),
            encoding: .utf8
        )

        #expect(mark.contains("M24 7L26.3 11.7"))
        #expect(mark.contains("M8 17.1"))
        #expect(!mark.contains("stroke-dasharray"))

        // 0.5.0 之前线上版本使用 18×18 / 36×36 模板位图，随系统浅深色自动反色。
        #expect(menuContents.contains("menu_bar_collect_dark.png"))
        #expect(menuContents.contains("menu_bar_collect_dark@2x.png"))
        #expect(menuContents.contains("\"template-rendering-intent\" : \"template\""))
        #expect(!menuContents.contains(".svg"))
        #expect(!menuContents.contains("preserves-vector-representation"))
        #expect(FileManager.default.fileExists(
            atPath: menuIconDirectory.appendingPathComponent("menu_bar_collect_dark.png").path
        ))
        #expect(FileManager.default.fileExists(
            atPath: menuIconDirectory.appendingPathComponent("menu_bar_collect_dark@2x.png").path
        ))
        #expect(!FileManager.default.fileExists(
            atPath: menuIconDirectory.appendingPathComponent("menu_bar_collect.svg").path
        ))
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
