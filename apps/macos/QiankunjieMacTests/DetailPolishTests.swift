import Foundation
import Testing
@testable import QiankunjieMac

/// 实机验收 13 项细节调整的静态回归。
struct DetailPolishTests {
    @Test func 融合顶栏保留标准交通灯且不再隐藏窗口工具栏() throws {
        let root = try 源码("App/RootWindow.swift")
        let window = try 源码("App/MainWindowSizer.swift")

        #expect(!root.contains(".toolbar(.hidden, for: .windowToolbar)"))
        #expect(window.contains(".closeButton"))
        #expect(window.contains(".miniaturizeButton"))
        #expect(window.contains(".zoomButton"))
        #expect(window.contains("standardWindowButton"))
        #expect(window.contains("titlebarAppearsTransparent = true"))
    }

    @Test func 列表工具栏移除会吞点击的拖拽层并保留悬停反馈() throws {
        let source = try 源码("Features/Library/LibraryToolbar.swift")

        #expect(!source.contains("MainWindowDragArea()"))
        #expect(!source.contains("WindowDragGesture()"))
        #expect(source.contains("isSearchButtonHovered"))
        #expect(source.contains("isSortMenuHovered"))
        #expect(source.contains("搜索资料库（⌘K）"))
        #expect(source.contains("排序与筛选"))
    }

    @Test func 详情区顶格铺满并用自绘顶栏取代原生安全区() throws {
        let root = try 源码("App/RootWindow.swift")
        let list = try 源码("Features/Library/CompactArticleListView.swift")
        let thinScroll = try 源码("Features/Library/ThinScrollView.swift")

        // 侧栏、详情区与两栏外壳都顶格铺满窗口，自绘 47/48pt 顶栏取代
        // 原生约 52pt 的标题栏安全区，彻底去掉列表与阅读器上方的大留白。
        let ignores = root.components(
            separatedBy: ".ignoresSafeArea(.container, edges: .top)"
        ).count - 1
        #expect(ignores >= 4)
        // 原生侧栏按钮修饰符必须挂在 NavigationSplitView 内部子视图上才生效。
        #expect(root.contains(".toolbar(removing: .sidebarToggle)"))
        #expect(root.contains(".toolbarBackgroundVisibility(.hidden, for: .windowToolbar)"))
        #expect(!root.contains(".toolbar(.hidden, for: .windowToolbar)"))
        #expect(!root.contains("尊重窗口 52pt 顶栏安全区"))
        #expect(root.contains("MainWindowSizer"))
        #expect(list.contains("ThinScrollView"))
        #expect(list.contains(".clipped()"))
        #expect(thinScroll.contains(".scrollEdgeEffectHidden(true, for: .top)"))
    }

    @Test func 交通灯避让随侧栏收展与两栏布局动态恢复() throws {
        let root = try 源码("App/RootWindow.swift")
        let sidebar = try 源码("App/SidebarView.swift")
        let libraryToolbar = try 源码("Features/Library/LibraryToolbar.swift")
        let readerToolbar = try 源码("Features/Reader/ReaderToolbar.swift")

        #expect(root.contains("listColumnNeedsTrafficLightClearance"))
        #expect(root.contains("detailColumnNeedsTrafficLightClearance"))
        #expect(root.contains("isSidebarCollapsed"))
        #expect(libraryToolbar.contains("showsTrafficLightClearance ? 78"))
        #expect(readerToolbar.contains("showsTrafficLightClearance ? 78"))
        // 侧栏顶部为交通灯留出 48pt 呼吸区，品牌行微调顶距保持视觉总高不变。
        #expect(sidebar.contains(".frame(height: 48)"))
        #expect(sidebar.contains(".padding(.top, 6)"))
        // 阅读器只留中间空白为拖拽区，不再让拖拽层盖住按钮。
        let dragAreas = readerToolbar.components(separatedBy: "MainWindowDragArea()").count - 1
        #expect(dragAreas == 1)
        #expect(readerToolbar.contains(".background(palette.canvasBackground)"))
    }

    @Test func 交通灯与全顶栏收展按钮统一对齐48pt中线() throws {
        let sizer = try 源码("App/MainWindowSizer.swift")
        let sidebar = try 源码("App/SidebarView.swift")
        let libraryToolbar = try 源码("Features/Library/LibraryToolbar.swift")
        let readerToolbar = try 源码("Features/Reader/ReaderToolbar.swift")
        let readerPane = try 源码("Features/Reader/ReaderPaneView.swift")
        let collectHistory = try 源码("Features/Collect/CollectHistoryView.swift")
        let collectFailure = try 源码("Features/Collect/CollectFailureDetailView.swift")
        let settings = try 源码("Features/Settings/SettingsView.swift")

        #expect(sizer.contains("enum TrafficLightAlignment"))
        #expect(sizer.contains("NSWindow.didResizeNotification"))
        #expect(sizer.contains("NSWindow.didEndLiveResizeNotification"))
        #expect(sizer.contains("NSWindow.didExitFullScreenNotification"))
        #expect(sizer.contains("NSView.frameDidChangeNotification"))
        #expect(sidebar.contains(".frame(height: 48)"))
        #expect(libraryToolbar.contains(".frame(minHeight: 48)"))
        #expect(readerToolbar.contains(".frame(height: 48)"))
        #expect(readerPane.contains(".frame(height: 48)"))
        #expect(collectHistory.contains(".frame(height: 48)"))
        #expect(collectFailure.contains(".frame(height: 48)"))
        #expect(settings.contains(".frame(height: 48)"))
    }

    @Test func 阅读器分段控件紧邻收藏按钮并右对齐() throws {
        let source = try 源码("Features/Reader/ReaderToolbar.swift")
        let segmentedIndex = try #require(source.range(of: "segmentedControl"))
        let tail = source[segmentedIndex.upperBound...]
        let favoriteIndex = try #require(tail.range(of: "favoriteButton"))
        let between = tail[..<favoriteIndex.lowerBound]

        #expect(!between.contains("Spacer(minLength: 12)"))
        #expect(source.contains("if showsReadingControls"))
        #expect(source.contains("ArticleExportMenu("))
        #expect(source.contains("showsTitleInMenu: true"))
    }

    @Test func 阅读器顶栏恢复正文宽度双态切换并与设置双向同步() throws {
        let toolbar = try 源码("Features/Reader/ReaderToolbar.swift")
        let reader = try 源码("Features/Reader/ReaderPaneView.swift")
        let root = try 源码("App/RootWindow.swift")

        #expect(toolbar.contains("var contentWidth: ReaderContentWidthPreference"))
        #expect(toolbar.contains("var onContentWidthChange: (ReaderContentWidthPreference) -> Void"))
        #expect(toolbar.contains("arrow.right.and.line.vertical.and.arrow.left"))
        #expect(toolbar.contains("arrow.left.and.line.vertical.and.arrow.right"))
        #expect(toolbar.contains("正文宽度：\\(preference.displayName)"))
        #expect(toolbar.contains("palette.accentGold"))
        #expect(toolbar.contains("palette.onAccentGold"))
        #expect(toolbar.contains("QiankunjieRadius.control"))

        let segmentedIndex = try #require(toolbar.range(of: "segmentedControl"))
        let tail = toolbar[segmentedIndex.upperBound...]
        let favoriteIndex = try #require(tail.range(of: "favoriteButton"))
        let between = String(tail[..<favoriteIndex.lowerBound])
        #expect(between.contains("if !isDeepAnalysisPresented"))
        #expect(between.contains("contentWidthControl"))

        #expect(reader.contains("contentWidth: readerContentWidth"))
        #expect(reader.contains("onContentWidthChange: onReaderContentWidthChange"))
        #expect(root.contains("readerContentWidth: model.settingsModel.readerContentWidth"))
        #expect(root.contains("model.settingsModel.setReaderContentWidth($0)"))
    }

    @Test func 更多菜单的导出子菜单带文字避免不可见选项() throws {
        let source = try 源码("Features/Reader/ArticleExportMenu.swift")

        #expect(source.contains("showsTitleInMenu"))
        #expect(source.contains("Label(\"导出文章\""))
    }

    @Test func 采集历史表头显式抬升并包含标题与数量描述() throws {
        let source = try 源码("Features/Collect/CollectHistoryView.swift")

        #expect(source.contains("Text(\"采集历史\")"))
        #expect(source.contains("共 \\(model.jobs.count) 条"))
    }

    @Test func 侧栏删除归档分类分组标题() throws {
        let source = try 源码("Features/Categories/SidebarArchiveCategoryGroup.swift")

        #expect(!source.contains("Text(\"归档分类\")"))
        #expect(source.contains("activeCategories"))
    }

    @Test func 命令浮窗使用统一毛玻璃底座并带关闭按钮() throws {
        let source = try 源码("Features/Search/CommandPaletteOverlay.swift")
        let container = try 源码("DesignSystem/ModalOverlayContainer.swift")
        let root = try 源码("App/RootWindow.swift")

        #expect(source.contains("ModalOverlayContainer("))
        #expect(source.contains("ModalCloseButton("))
        #expect(source.contains("focusEffectDisabled()"))
        #expect(source.contains("showsBorder: false"))
        #expect(source.contains("palette.goldShimmer"))
        #expect(source.contains(".frame(width: 580, height: cardHeight)"))

        // 通透毛玻璃与轻暗幕、去焦点黄边都收敛在统一底座里。
        #expect(container.contains(".ultraThinMaterial"))
        #expect(container.contains(".frame(maxWidth: .infinity, maxHeight: .infinity)"))
        #expect(container.contains(".focusEffectDisabled()"))
        #expect(container.contains("onExitCommand"))
        #expect(container.contains("colorScheme == .dark ? 0.18 : 0.08"))

        // 主窗口内触发的快速采集走同一套蒙层，窗口不在前台时才回退 NSPanel。
        #expect(root.contains("isQuickCollectPresented"))
        #expect(root.contains("ModalOverlayContainer(onDismiss: dismissQuickCollect)"))
        #expect(root.contains("QuickCollectCard("))
        #expect(root.contains("presentCollectPanel()"))
    }

    @Test func 快速采集浮窗在可见屏幕内居中() throws {
        let source = try 源码("Features/Collect/QuickCollectPanel.swift")

        #expect(source.contains("visibleFrame.midX"))
        #expect(source.contains("visibleFrame.midY"))
        #expect(source.contains("width: 490"))
        #expect(!source.contains("buttonFrame.midX"))
    }

    @Test func 菜单栏弹窗从图标下缘锚定并重做四段式布局() throws {
        let panel = try 源码("AppKit/MenuBarPopoverPanel.swift")
        let view = try 源码("Features/Collect/MenuBarPopoverView.swift")
        let controller = try 源码("AppKit/MenuBarController.swift")

        // 锚定：箭头贴图标底缘，宽度 356，水平按屏幕边距钳位。
        #expect(panel.contains("buttonFrame.minY - 2"))
        #expect(panel.contains("buttonFrame.midX"))
        #expect(panel.contains("static let width: CGFloat = 356"))
        #expect(panel.contains("edgeMargin"))
        #expect(panel.contains("presentationEpoch"))
        #expect(panel.contains("escapeRequest"))
        #expect(!panel.contains("visibleFrame.midY"))

        // 四段式：顶部账号/入口、核心采集、最近采集、底部快捷键状态。
        #expect(view.contains("MenuBarPopoverShape"))
        #expect(view.contains("打开主窗口"))
        #expect(view.contains("最近采集"))
        #expect(view.contains("查看全部"))
        #expect(view.contains("收纳入戒 ↩"))
        #expect(view.contains("全局快捷键已关闭"))

        // 左键走菜单栏弹窗，主窗口入口仍走居中面板。
        #expect(controller.contains("menuBarPopover.toggleFromStatusItem"))
        #expect(controller.contains("menuBarPopover?.dismiss()"))
    }

    @Test func 侧栏选中态统一为实心填充与160毫秒动效() throws {
        let sidebar = try 源码("App/SidebarView.swift")
        let archive = try 源码("Features/Categories/SidebarArchiveCategoryGroup.swift")

        #expect(sidebar.contains("enum SidebarSelectionStyle"))
        #expect(sidebar.contains("animationDuration: TimeInterval = 0.16"))
        #expect(sidebar.contains("SidebarSelectionStyle.fill(palette)"))
        #expect(sidebar.contains("accessibilityReduceMotion"))
        #expect(archive.contains("SidebarSelectionStyle.fill(palette)"))
        #expect(archive.contains("SidebarSelectionStyle.animationDuration"))
        #expect(archive.contains("reduceMotion"))
    }

    @Test func 采集历史与设置收进账号上拉菜单() throws {
        let source = try 源码("App/SidebarView.swift")

        #expect(!source.contains("private func footerRow("))
        #expect(source.contains("AccountMenuView("))
        #expect(source.contains("\"采集历史\""))
        #expect(source.contains("\"设置\""))
        #expect(source.contains("arrowEdge: .top"))
        #expect(source.contains("账号操作"))
    }

    @Test func 加载态使用骨架并尊重减弱动态效果() throws {
        let skeleton = try 源码("DesignSystem/SkeletonViews.swift")
        let list = try 源码("Features/Library/CompactArticleListView.swift")
        let reader = try 源码("Features/Reader/ReaderPaneView.swift")

        #expect(skeleton.contains("ArticleListSkeletonView"))
        #expect(skeleton.contains("ReaderArticleSkeletonView"))
        #expect(skeleton.contains("accessibilityReduceMotion"))
        #expect(skeleton.contains("TimelineView(.animation"))
        #expect(skeleton.contains("aspectRatio(2.35"))
        #expect(list.contains("ArticleListSkeletonView()"))
        #expect(reader.contains("ReaderArticleSkeletonView()"))
        // 切换文章立即展示鱼骨，不再等待 250ms 或回退旧文章。
        #expect(reader.contains("loadingReader"))
        #expect(!reader.contains("showsArticleLoadingPlaceholder"))
        #expect(reader.contains("onContentReady: markWebContentReady"))
    }

    @Test func 封面图置顶且摘要与正文分割收紧() throws {
        let readerWeb = try 源码("Features/Reader/ReaderWebView.swift")
        let composer = try 源码("Features/Reader/ReaderDocumentComposer.swift")

        #expect(readerWeb.contains(".storing-cover + .storing-reader-header"))
        #expect(readerWeb.contains("padding-top: 4px !important"))
        #expect(readerWeb.contains("margin: 6px 0 0 !important"))
        #expect(readerWeb.contains("margin: 6px 0 10px !important"))
        #expect(readerWeb.contains("margin: 20px 0 18px !important"))
        #expect(readerWeb.contains("[.caseInsensitive, .anchored]"))
        #expect(readerWeb.contains(#""<figure class=\"storing-cover\"""#))
        #expect(!composer.contains("storing-ai-watermark"))
    }

    @Test func 快捷键总开关接入设置与菜单注册() throws {
        let settings = try 源码("Features/Settings/SettingsPanels.swift")
        let app = try 源码("App/QiankunjieApp.swift")
        let root = try 源码("App/RootWindow.swift")

        #expect(settings.contains("启用快捷键"))
        #expect(settings.contains("shortcutEnabledBinding"))
        #expect(settings.contains("setShortcutsEnabled"))
        #expect(app.contains("commandPaletteShortcut"))
        #expect(app.contains("KeyboardShortcut(\"k\", modifiers: .command)"))
        #expect(root.contains("guard model.shortcutSettings.isEnabled"))
        #expect(root.contains("setShortcutsEnabled(model.shortcutSettings.isEnabled)"))
    }

    @Test func 退出登录入口统一走确认弹窗() throws {
        let root = try 源码("App/RootWindow.swift")
        let settings = try 源码("Features/Settings/SettingsPanels.swift")
        let app = try 源码("App/QiankunjieApp.swift")
        let model = try 源码("Features/Settings/SettingsModel.swift")

        #expect(model.contains("isLogoutConfirmationPresented"))
        #expect(model.contains("func requestLogout()"))
        #expect(root.contains(".confirmationDialog("))
        #expect(root.contains("await model.didLogout()"))
        #expect(settings.contains("requestLogout()"))
        #expect(app.contains("requestLogout()"))
    }

    @Test func 列表日期带发布或采集前缀并保留完整日期提示() throws {
        let source = try 源码("Features/Library/CompactArticleListView.swift")

        #expect(source.contains("enum ArticleListDatePresentation"))
        #expect(source.contains("\"发布 · \\(relative)\""))
        #expect(source.contains("\"采集 · \\(relative)\""))
        #expect(source.contains("发布时间："))
        #expect(source.contains("采集时间："))
        #expect(!source.contains("private func displayTime("))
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
