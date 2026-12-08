import QiankunjieAuth
import QiankunjieDesignSystem
import QiankunjieCollect
import QiankunjieCore
import QiankunjieLibrary
import AppKit
import Combine
import SwiftUI

struct RootWindow: View {
    @Bindable var model: AppModel
    @Binding var menuBarController: MenuBarController?
    @Environment(\.openWindow) private var openWindow
    @State private var sidebarVisibility: NavigationSplitViewVisibility = .all
    @State private var availableWidth: CGFloat = 1200
    @State private var isOpeningMainWindow = false
    @State private var contentColumnWidthOverride: CGFloat?
    @State private var readingActivity = ReadingActivityStore()
    @State private var isQuickCollectPresented = false
    @State private var localKeyMonitor: Any?
    private let layoutPolicy = AppShellLayoutPolicy()

    var body: some View {
        QiankunjieTheme(
            style: model.settingsModel.themeStyle,
            colorScheme: model.settingsModel.resolvedColorScheme
        ) {
            mainInterface
                .preferredColorScheme(model.settingsModel.resolvedColorScheme)
                .background(MainWindowSizer())
                .overlay {
                    if model.isLoginPresented {
                        LoginOverlay(
                            authModel: model.authModel,
                            onAuthenticated: model.didAuthenticate,
                            onCancel: model.dismissLogin
                        )
                        .transition(.opacity)
                    }
                }
                .confirmationDialog(
                    "退出登录？",
                    isPresented: Binding(
                        get: { model.settingsModel.isLogoutConfirmationPresented },
                        set: { isPresented in
                            if !isPresented {
                                model.settingsModel.cancelLogout()
                            }
                        }
                    ),
                    titleVisibility: .visible
                ) {
                    Button("退出登录", role: .destructive) {
                        Task {
                            await model.didLogout()
                        }
                    }
                    Button("取消", role: .cancel) {
                        model.settingsModel.cancelLogout()
                    }
                } message: {
                    Text("退出后需要重新登录才能同步文章与分类；本机缓存不会立即删除。")
                }
                .overlay {
                    if model.isCommandPalettePresented {
                        CommandPaletteOverlay(
                            searchModel: model.searchModel,
                            commands: paletteCommands,
                            onSelectArticle: { article in
                                model.selectSearchArticle(article)
                                model.dismissCommandPalette()
                            },
                            onClose: model.closeSearch
                        )
                        .transition(.opacity)
                    }
                }
                .overlay {
                    if isQuickCollectPresented {
                        ModalOverlayContainer(onDismiss: dismissQuickCollect) {
                            QuickCollectCard(
                                model: model.collectModel,
                                authModel: model.authModel,
                                onAuthenticated: model.didAuthenticate,
                                onRequestLogin: {
                                    dismissQuickCollect()
                                    model.presentLogin()
                                },
                                onFinished: dismissQuickCollect,
                                showsBorder: false,
                                onClose: dismissQuickCollect
                            )
                            .transition(
                                .opacity.combined(
                                    with: .scale(scale: 0.985, anchor: .center)
                                )
                            )
                        }
                        .transition(.opacity)
                    }
                }
        }
    }

    private var palette: ResolvedThemePalette {
        ResolvedThemePalette.resolve(
            style: model.settingsModel.themeStyle,
            colorScheme: model.settingsModel.resolvedColorScheme
        )
    }

    private var mainInterface: some View {
        shell
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.width
            } action: { newValue in
                availableWidth = newValue
            }
            .dynamicTypeSize(model.settingsModel.appFont.dynamicTypeSize)
            .qiankunjieAppFontScale(model.settingsModel.appFont.uiScale)
            .background(palette.canvasBackground)
            .tint(palette.accentGold)
            .onAppear {
                installMenuBarIfNeeded()
                installLocalKeyMonitor()
            }
            .onDisappear {
                removeLocalKeyMonitor()
            }
            .onReceive(NotificationCenter.default.publisher(for: .qiankunjieOpenCollect)) { _ in
                presentQuickCollect()
            }
            .onChange(of: model.user?.id, initial: true) { _, userID in
                readingActivity.prepareUser(userID)
            }
            .onChange(of: model.isFocusMode) { _, isEnabled in
                withAnimation(.easeOut(duration: 0.18)) {
                    sidebarVisibility = isEnabled ? .detailOnly : .all
                }
            }
    }

    private var layout: AppShellLayout {
        layoutPolicy.layout(
            availableWidth: availableWidth,
            selectedArticleID: model.selectedArticleID,
            destination: model.destination
        )
    }

    /// 宽窗口中的资料库与设置类页面共用同一套两栏外壳。
    /// 资料库列表和阅读栏在详情区内使用稳定的显式分栏，跨分组切换时只替换详情内容，
    /// 避免全局侧栏被销毁重建。
    @ViewBuilder
    private var shell: some View {
        Group {
            switch layout {
            case .threeColumns, .settings:
                workspaceShell
            case .listDetail:
                listDetailShell
            }
        }
        .background(palette.canvasBackground)
    }

    private var isSidebarCollapsed: Bool {
        sidebarVisibility == .detailOnly || model.isFocusMode
    }

    /// 详情区已顶格铺满窗口，交通灯只可能盖住最左栏：
    /// 侧栏收起时是列表（或两栏模式下的列表），专注模式与两栏收窄后则是阅读/设置区。
    private var listColumnNeedsTrafficLightClearance: Bool {
        if case .listDetail = layout {
            return !isSidebarCollapsed
        }
        return isSidebarCollapsed && !model.isFocusMode
    }

    private var detailColumnNeedsTrafficLightClearance: Bool {
        switch layout {
        case .listDetail:
            return isSidebarCollapsed
        case .settings:
            return isSidebarCollapsed
        case .threeColumns:
            return model.isFocusMode
        }
    }

    /// 侧栏收起时，展开入口只出现在最左栏：
    /// 列表栏存在就只给列表栏一个，只有列表栏也被隐藏时才交给阅读器/设置页。
    private var revealButtonPlacement: ShellRevealButtonPolicy.Placement {
        ShellRevealButtonPolicy().placement(
            layout: layout,
            isSidebarCollapsed: isSidebarCollapsed,
            isFocusMode: model.isFocusMode
        )
    }

    private var listColumnRevealHandler: (() -> Void)? {
        guard revealButtonPlacement.contains(.listColumn) else { return nil }
        return toggleSidebar
    }

    private var detailColumnRevealHandler: (() -> Void)? {
        guard revealButtonPlacement.contains(.detailColumn) else { return nil }
        return toggleSidebar
    }

    private var workspaceShell: some View {
        NavigationSplitView(columnVisibility: $sidebarVisibility) {
            SidebarView(
                model: model,
                destinationSelection: destinationSelection,
                readingActivity: readingActivity,
                onShowAbout: showAboutPanel,
                onToggleSidebar: toggleSidebar
            )
            .ignoresSafeArea(.container, edges: .top)
            .navigationSplitViewColumnWidth(min: 196, ideal: 220, max: 260)
            .toolbar(removing: .sidebarToggle)
            .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        } detail: {
            Group {
                if layout == .settings {
                    settingsContent
                } else {
                    libraryWorkspace
                }
            }
            // 顶格铺满窗口：自绘 47/48pt 顶栏取代原生标题栏安全区，
            // 避免列表与阅读器上方出现约 52pt 的空白带。
            .ignoresSafeArea(.container, edges: .top)
            .toolbar(removing: .sidebarToggle)
            .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        }
        .navigationSplitViewStyle(.automatic)
    }

    /// 两栏外壳的详情区，再拆分出资料库列表和阅读栏。
    /// 列表使用显式宽度，阅读器内容变化时不能反过来重新分配分栏比例。
    private var libraryWorkspace: some View {
        Group {
            if model.isFocusMode {
                workspaceDetail
            } else {
                LibraryWorkspaceView(
                    overrideWidth: contentColumnWidthOverride,
                    onCommitWidth: { width in
                        contentColumnWidthOverride = width
                    }
                ) {
                    listColumn
                } reader: {
                    workspaceDetail
                }
            }
        }
    }

    private var listDetailShell: some View {
        NavigationSplitView(columnVisibility: $sidebarVisibility) {
            listColumn
                .ignoresSafeArea(.container, edges: .top)
                .toolbar(removing: .sidebarToggle)
                .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        } detail: {
            workspaceDetail
                .ignoresSafeArea(.container, edges: .top)
                .toolbar(removing: .sidebarToggle)
                .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        }
        .navigationSplitViewStyle(.automatic)
    }

    private func toggleSidebar() {
        withAnimation(.easeOut(duration: 0.18)) {
            if model.isFocusMode {
                model.setFocusMode(false)
                sidebarVisibility = .all
            } else {
                sidebarVisibility = sidebarVisibility == .detailOnly ? .all : .detailOnly
            }
        }
    }

    private func toggleFocusMode() {
        model.toggleFocusMode()
    }

    @ViewBuilder
    private var workspaceDetail: some View {
        if let job = model.selectedFailedCollectJob {
            CollectFailureDetailView(
                job: job,
                isRetrying: model.collectModel.mutatingJobIDs.contains(job.id),
                showsTrafficLightClearance: detailColumnNeedsTrafficLightClearance,
                onShowSidebar: detailColumnRevealHandler,
                onRetry: {
                    Task {
                        await model.collectModel.retry(jobID: job.id)
                    }
                },
                onClose: model.closeCollectFailureDetail
            )
            .id(job.id)
        } else if model.destination == .collectHistory, model.selectedArticleID == nil {
            CollectHistoryEmptyDetailView(
                isAuthenticated: model.isAuthenticated,
                showsTrafficLightClearance: detailColumnNeedsTrafficLightClearance,
                onShowSidebar: detailColumnRevealHandler,
                onCollect: {
                    NotificationCenter.default.post(name: .qiankunjieOpenCollect, object: nil)
                },
                onLogin: model.presentLogin
            )
        } else {
            readerPane
        }
    }

    private var settingsContent: some View {
        Group {
            if model.destination == .admin {
                AdminSettingsView(repository: model.authModel.repository)
            } else if model.destination == .categories {
                if model.isAuthenticated {
                    CategoryManagementView(catalog: model.categoryCatalog)
                } else {
                    GuestAccessView(
                        title: "登录后管理分类",
                        message: "当前账号未登录，登录后即可管理分类。"
                    ) {
                        model.presentLogin()
                    }
                }
            } else {
                SettingsView(
                    model: model,
                    menuBarController: menuBarController,
                    onLogin: model.presentLogin,
                    updateCheckRequestID: model.updateCheckRequestID,
                    showsTrafficLightClearance: detailColumnNeedsTrafficLightClearance,
                    onShowSidebar: detailColumnRevealHandler
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var listColumn: some View {
        Group {
            if model.destination.requiresAuthentication, !model.isAuthenticated {
                GuestAccessView(
                    title: "登录后查看\(model.destination.title)",
                    message: "当前账号未登录，登录后即可查看\(model.destination.title)内容。"
                ) {
                    model.presentLogin()
                }
            } else if let libraryView = model.destination.libraryView {
                libraryList(
                    title: model.destination.title,
                    filter: .all
                )
                .id(libraryView)
            } else if model.destination == .deepAnalysis {
                libraryList(title: "深度解析", filter: .deepAnalysis)
                    .id(AppDestination.deepAnalysis)
            } else if model.destination == .collectHistory {
                CollectHistoryView(
                    model: model.collectModel,
                    onSelectJob: model.selectCollectHistoryJob,
                    selectedArticleID: model.selectedArticleID,
                    selectedFailedJobID: model.selectedFailedCollectJob?.id,
                    showsTrafficLightClearance: listColumnNeedsTrafficLightClearance,
                    onShowSidebar: listColumnRevealHandler,
                    onRequestLogin: model.presentLogin
                )
            } else {
                LibraryPlaceholderView(destination: model.destination)
            }
        }
    }

    private func libraryList(
        title: String,
        filter: ArticleListContentFilter
    ) -> some View {
        CompactArticleListView(
            model: model.libraryModel,
            categoryCatalog: model.categoryCatalog,
            readingActivity: readingActivity,
            selectedCategoryID: model.selectedCategoryID,
            onSelectCategory: model.selectCategory,
            selection: articleSelection,
            presentationMode: presentationModeBinding,
            listTitle: title,
            contentFilter: filter,
            showsTrafficLightClearance: listColumnNeedsTrafficLightClearance,
            onShowSidebar: listColumnRevealHandler,
            onSearch: { model.openSearch() }
        )
    }

    private var articleSelection: Binding<Int?> {
        Binding(
            get: { model.selectedArticleID },
            set: { model.selectArticle($0) }
        )
    }

    @AppStorage("library.articlePresentation") private var articlePresentationRawValue = ArticleListPresentationMode.compactList.rawValue

    private var presentationModeBinding: Binding<ArticleListPresentationMode> {
        Binding(
            get: {
                ArticleListPresentationMode(rawValue: articlePresentationRawValue) ?? .compactList
            },
            set: { articlePresentationRawValue = $0.rawValue }
        )
    }

    private var readerPane: some View {
        ReaderPaneView(
            selection: model.selectedReaderSelection,
            userID: model.user?.id,
            categoryCatalog: model.categoryCatalog,
            appFont: model.settingsModel.appFont,
            readerContentWidth: model.settingsModel.readerContentWidth,
            onReaderContentWidthChange: {
                model.settingsModel.setReaderContentWidth($0)
            },
            readerMeasure: model.settingsModel.readerMeasure,
            positionStore: model.readerPositionStore,
            articleCache: model.readerArticleCache,
            webCache: model.readerWebCache,
            networkClient: model.readerAPIClient,
            readingActivity: readingActivity,
            showReadingProgressBar: model.settingsModel.showReadingProgressBar,
            breadcrumbTitle: readerBreadcrumbTitle,
            inboxCount: model.libraryModel.count(for: .inbox) ?? 0,
            isFocusMode: model.isFocusMode,
            isCollectHistoryContext: model.destination == .collectHistory,
            showsTrafficLightClearance: detailColumnNeedsTrafficLightClearance,
            onShowSidebar: detailColumnRevealHandler,
            onToggleFocus: toggleFocusMode,
            onOpenLastRead: { model.selectArticle($0) },
            onCollect: {
                NotificationCenter.default.post(name: .qiankunjieOpenCollect, object: nil)
            },
            onSearch: {
                model.openSearch()
            },
            onCollectHistory: {
                model.selectDestination(.collectHistory)
            },
            onOpenSettings: {
                model.selectDestination(.settings)
            },
            onClose: {
                model.closeArticle()
            },
            onLibraryDidChange: {
                model.handleLibraryDidChange()
            },
            onCategoryAffectingChange: {
                model.handleCategoryCatalogAffectingChange()
            }
        )
    }

    private var readerBreadcrumbTitle: String {
        if model.destination == .archive, let categoryID = model.selectedCategoryID,
           let category = model.categoryCatalog.activeCategories.first(where: { $0.id == categoryID }) {
            return category.name
        }
        return model.destination.title
    }

    /// 主窗口在前台时用与搜索一致的居中毛玻璃蒙层；
    /// 窗口关闭或应用在后台时回退到独立 NSPanel，保证全局采集不中断。
    private func presentQuickCollect() {
        installMenuBarIfNeeded()
        guard
            let window = NSApp.keyWindow,
            !(window is NSPanel),
            window.isVisible
        else {
            menuBarController?.presentCollectPanel()
            return
        }
        model.dismissCommandPalette()
        withAnimation(.easeOut(duration: 0.16)) {
            isQuickCollectPresented = true
        }
    }

    private func dismissQuickCollect() {
        withAnimation(.easeOut(duration: 0.16)) {
            isQuickCollectPresented = false
        }
    }

    private func installMenuBarIfNeeded() {
        guard menuBarController == nil else { return }

        let controller = MenuBarController(
            appModel: model,
            shortcut: model.shortcutSettings.shortcut,
            shortcutSettings: model.shortcutSettings,
            onShowMainWindow: { showMainWindow() },
            actions: MenuBarActions(
                openMainWindow: {
                    showMainWindow()
                },
                openSettings: {
                    showMainWindow(destination: .settings)
                },
                checkForUpdates: {
                    showMainWindow(destination: .settings) {
                        model.requestUpdateCheck()
                    }
                },
                reportIssue: openIssueReport,
                about: showAboutPanel,
                quit: {
                    NSApp.terminate(nil)
                }
            )
        )
        controller.setShortcutsEnabled(model.shortcutSettings.isEnabled)
        controller.start()
        menuBarController = controller
    }

    private func showMainWindow(
        destination: AppDestination? = nil,
        afterWindowShown: (() -> Void)? = nil
    ) {
        NSApp.setActivationPolicy(.regular)

        if let existingWindow = MainWindowIdentity.existingWindow(in: NSApp.windows) {
            presentMainWindow(
                existingWindow,
                destination: destination,
                afterWindowShown: afterWindowShown
            )
            return
        }

        guard !isOpeningMainWindow else { return }
        isOpeningMainWindow = true
        openWindow(id: "main")
        DispatchQueue.main.async {
            // 新窗口是异步创建的，等窗口真正出现后再落导航位置，
            // 否则会被启动阶段的登录状态同步重置回首页。
            isOpeningMainWindow = false
            let mainWindow = MainWindowIdentity.existingWindow(in: NSApp.windows)
                ?? NSApp.windows.first { !($0 is NSPanel) }
            guard let mainWindow else {
                afterWindowShown?()
                return
            }
            MainWindowIdentity.configure(mainWindow)
            presentMainWindow(
                mainWindow,
                destination: destination,
                afterWindowShown: afterWindowShown
            )
        }
    }

    private func presentMainWindow(
        _ window: NSWindow,
        destination: AppDestination?,
        afterWindowShown: (() -> Void)?
    ) {
        if let destination {
            model.selectDestination(destination)
        }
        window.deminiaturize(nil)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        afterWindowShown?()
    }

    private func showAboutPanel() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        openWindow(id: "about")
    }

    private func openIssueReport() {
        var components = URLComponents(
            string: "https://github.com/dick86114/storing/issues/new"
        )
        components?.queryItems = [
            URLQueryItem(name: "title", value: "[macOS] "),
            URLQueryItem(
                name: "body",
                value: """
                **应用版本**：\(QiankunjieMacMetadata.appVersion)
                **系统版本**：\(ProcessInfo.processInfo.operatingSystemVersionString)

                ### 问题描述

                """
            ),
        ]
        guard let url = components?.url else { return }
        NSWorkspace.shared.open(url)
    }

    private var paletteCommands: [CommandPaletteCommand] {
        [
            CommandPaletteCommand(
                id: "collect",
                title: "快速采集",
                subtitle: "粘贴链接收纳入戒",
                systemImage: "plus.rectangle.on.rectangle",
                shortcut: "⌥⌘S"
            ) {
                presentQuickCollect()
            },
            CommandPaletteCommand(
                id: "theme",
                title: "切换主题",
                subtitle: "黛青墨玉 / 星曜鎏金",
                systemImage: "paintpalette",
                shortcut: nil
            ) {
                model.toggleThemeStyle()
            },
            CommandPaletteCommand(
                id: "appearance",
                title: "切换深浅色",
                subtitle: "浅色 / 深色",
                systemImage: "circle.lefthalf.filled",
                shortcut: nil
            ) {
                model.toggleAppearanceMode()
            },
            CommandPaletteCommand(
                id: "focus",
                title: "专注模式",
                subtitle: "隐藏侧栏与列表",
                systemImage: "arrow.up.left.and.arrow.down.right",
                shortcut: "⌘\\"
            ) {
                model.toggleFocusMode()
            },
            CommandPaletteCommand(
                id: "settings",
                title: "打开设置",
                subtitle: "外观、AI 与通用设置",
                systemImage: "gearshape",
                shortcut: "⌘,"
            ) {
                model.selectDestination(.settings)
            },
        ]
    }

    private func installLocalKeyMonitor() {
        guard localKeyMonitor == nil else { return }
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let handled = MainActor.assumeIsolated { () -> Bool in
                handleLocalKeyEvent(event) == nil
            }
            return handled ? nil : event
        }
    }

    private func removeLocalKeyMonitor() {
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
    }


    /// 纯按键快捷键只在没有文本输入、弹窗或面板时生效，避免抢走搜索框输入。
    private func handleLocalKeyEvent(_ event: NSEvent) -> NSEvent? {
        guard model.shortcutSettings.isEnabled else { return event }
        guard
            !model.isCommandPalettePresented,
            !model.isLoginPresented,
            event.modifierFlags.intersection([.command, .control, .option]).isEmpty
        else { return event }

        guard
            let window = NSApp.keyWindow,
            !(window is NSPanel),
            window.sheetParent == nil
        else { return event }

        if let responder = window.firstResponder,
           responder is NSText || responder is NSTextView {
            return event
        }

        switch event.keyCode {
        case 125:
            model.selectAdjacentArticle(offset: 1)
            return nil
        case 126:
            model.selectAdjacentArticle(offset: -1)
            return nil
        default:
            break
        }

        switch event.charactersIgnoringModifiers?.lowercased() {
        case "f":
            model.toggleThemeStyle()
            return nil
        case "t":
            model.toggleAppearanceMode()
            return nil
        default:
            break
        }

        guard model.selectedArticleID != nil else { return event }

        switch event.charactersIgnoringModifiers?.lowercased() {
        case "j":
            model.selectAdjacentArticle(offset: 1)
            return nil
        case "k":
            model.selectAdjacentArticle(offset: -1)
            return nil
        case "s":
            NotificationCenter.default.post(name: .qiankunjieToggleFavorite, object: nil)
            return nil
        case "e":
            NotificationCenter.default.post(name: .qiankunjieArchiveArticle, object: nil)
            return nil
        case "r":
            NotificationCenter.default.post(name: .qiankunjieRefetchArticle, object: nil)
            return nil
        default:
            return event
        }
    }

    private var destinationSelection: Binding<AppDestination> {
        Binding(
            get: { model.destination },
            set: { model.selectDestination($0) }
        )
    }
}

private struct GuestAccessView: View {
    let title: String
    let message: String
    let onLogin: () -> Void
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.badge.key")
                .font(.system(size: 36))
                .foregroundStyle(.secondary)

            VStack(spacing: 8) {
                Text(title)
                    .font(.title3.weight(.semibold))

                Text(message)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            Button("登录", action: onLogin)
                .buttonStyle(.borderedProminent)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.canvasBackground)
    }
}

private struct LoginOverlay: View {
    let authModel: AuthModel
    let onAuthenticated: @MainActor () -> Void
    let onCancel: () -> Void

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.black.opacity(0.46))
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture(perform: onCancel)

            LoginView(
                authModel: authModel,
                onAuthenticated: onAuthenticated,
                onCancel: onCancel
            )
            .onTapGesture {}
        }
        .transition(.opacity)
    }
}

private struct LibraryPlaceholderView: View {
    let destination: AppDestination

    var body: some View {
        ContentUnavailableView(
            "暂无内容",
            systemImage: "list.bullet.rectangle",
            description: Text(destination.title)
        )
    }
}
