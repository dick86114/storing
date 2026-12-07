import Foundation
import Testing
@testable import QiankunjieMac

/// Phase 1 地基止血的静态回归：这些行为依赖 SwiftUI 源码结构，
/// 用源码断言锁住，避免后续页面重塑时无意回退。
struct Phase1VisualFoundationTests {
    @Test func 根窗口注入双主题并移除全局字体覆写() throws {
        let source = try 源码("App/RootWindow.swift")

        #expect(source.contains("QiankunjieTheme("))
        #expect(source.contains("style: model.settingsModel.themeStyle"))
        #expect(source.contains(".tint(palette.accentGold)"))
        #expect(source.contains("palette.canvasBackground"))
        #expect(!source.contains("environment(\\.font,"))
        #expect(!source.contains("WorkspacePalette"))
    }

    @Test func 侧栏采集入口零延迟并移除脉冲圆钮() throws {
        let source = try 源码("App/SidebarView.swift")

        #expect(source.contains("topCollectButton"))
        #expect(source.contains("showsCollectPopover = true"))
        #expect(!source.contains("milliseconds(260)"))
        #expect(!source.contains("showsCollectPulse"))
        #expect(!source.contains("sidebarCollectButton"))
        #expect(!source.contains("collectIconRotation"))
    }

    @Test func 工具栏移除手绘排序图标与重复控件噪音() throws {
        let source = try 源码("Features/Library/LibraryToolbar.swift")

        #expect(!source.contains("LibrarySortOrderIcon"))
        #expect(source.contains("arrow.up"))
        #expect(source.contains("model.view != .archive"))
        #expect(source.contains("palette.subtleFill"))
        // 刷新按钮不再在 label 背景之外再套一层 controlSurface。
        #expect(!source.contains(".animation(.easeOut(duration: 0.16), value: isRefreshButtonHovered)\n        .background { controlSurface }"))
    }

    @Test func 阅读器深色交互控件使用高对比主题色() throws {
        let actionBar = try 源码("Features/Reader/ArticleActionBar.swift")
        let reader = try 源码("Features/Reader/ReaderPaneView.swift")

        #expect(actionBar.contains("palette.onAccentGold"))
        #expect(actionBar.contains("palette.accentSoftPill"))
        #expect(!actionBar.contains("QiankunjieColors.lightAccent"))
        #expect(!actionBar.contains("colorScheme == .dark ? .white : .black"))
        #expect(reader.contains("Color.black.opacity(0.65)"))
        #expect(!reader.contains(".background(.white.opacity(0.9), in: Circle())"))
    }

    @Test func 全应用不存在反macOS交互实现() throws {
        let interaction = try 源码("DesignSystem/Interaction.swift")
        let app = try 源码("App/QiankunjieApp.swift")

        #expect(!interaction.contains("InteractiveClickFeedbackView"))
        #expect(!interaction.contains("NSCursor.pointingHand"))
        #expect(!interaction.contains("AXUIElementCopyElementAtPosition"))
        #expect(!interaction.contains("scaleEffect"))
        #expect(!interaction.contains(".brightness("))
        #expect(!app.contains("AppInteractionCoordinator"))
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
