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
    @State private var isFocusMode = false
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
                // 旧静态色板是全局桥接，主题切换时强制重建整棵视图树以刷新颜色。
                .id(model.settingsModel.themeStyle)
                .transition(.opacity)
                .animation(
                    .easeOut(duration: 0.18),
                    value: model.settingsModel.themeStyle
                )
        }
    }

    private var palette: ResolvedThemePalette {
        ResolvedThemePalette.resolve(
            style: model.settingsModel.themeStyle,
            colorScheme: model.settingsModel.resolvedColorScheme
        )
    }

    private var mainInterface: some View {
        Group {
            if model.isSearchPresented {
                searchShell
            } else {
                shell
            }
        }
        .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.width
            } action: { newValue in
                availableWidth = newValue
            }
            .dynamicTypeSize(model.settingsModel.appFont.dynamicTypeSize)
            .qiankunjieAppFontScale(model.settingsModel.appFont.uiScale)
            .background(palette.canvasBackground)
            .tint(palette.accentGold)
            .toolbar {
                rootToolbar
            }
            .onAppear {
                installMenuBarIfNeeded()
            }
            .onReceive(NotificationCenter.default.publisher(for: .qiankunjieOpenCollect)) { _ in
                installMenuBarIfNeeded()
                menuBarController?.presentCollectPanel()
            }
            .onChange(of: model.user?.id, initial: true) { _, userID in
                readingActivity.prepareUser(userID)
            }
            .onChange(of: model.selectedArticleID) { _, articleID in
                if articleID == nil, isFocusMode {
                    setFocusMode(false)
                }
            }
            .background {
                Button("") {
                    toggleFocusMode()
                }
                .keyboardShortcut("\\", modifiers: .command)
                .opacity(0)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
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

    private var workspaceShell: some View {
        NavigationSplitView(columnVisibility: $sidebarVisibility) {
            SidebarView(
                model: model,
                destinationSelection: destinationSelection,
                readingActivity: readingActivity,
                onShowAbout: showAboutPanel
            )
                .navigationSplitViewColumnWidth(min: 196, ideal: 220, max: 260)
        } detail: {
            if layout == .settings {
                settingsContent
            } else {
                libraryWorkspace
            }
        }
        .navigationSplitViewStyle(.automatic)
    }

    /// 两栏外壳的详情区，再拆分出资料库列表和阅读栏。
    /// 列表使用显式宽度，阅读器内容变化时不能反过来重新分配分栏比例。
    private var libraryWorkspace: some View {
        Group {
            if isFocusMode {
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
        } detail: {
            workspaceDetail
        }
        .navigationSplitViewStyle(.automatic)
    }

    private func toggleFocusMode() {
        guard model.selectedArticleID != nil else { return }
        setFocusMode(!isFocusMode)
    }

    private func setFocusMode(_ enabled: Bool) {
        isFocusMode = enabled
        withAnimation(.easeOut(duration: 0.18)) {
            sidebarVisibility = enabled ? .detailOnly : .all
        }
    }

    @ViewBuilder
    private var workspaceDetail: some View {
        if let job = model.selectedFailedCollectJob {
            CollectFailureDetailView(
                job: job,
                isRetrying: model.collectModel.mutatingJobIDs.contains(job.id),
                onRetry: {
                    Task {
                        await model.collectModel.retry(jobID: job.id)
                    }
                },
                onClose: model.closeCollectFailureDetail
            )
            .id(job.id)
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
                    updateCheckRequestID: model.updateCheckRequestID
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .toolbar {
            contentColumnTitleToolbarItem
        }
    }

    private var searchShell: some View {
        HStack(spacing: 0) {
            SearchWorkspaceView(
                model: model.searchModel,
                selection: articleSelection,
                onSelect: model.selectSearchArticle,
                onClose: model.closeSearch
            )
            .frame(width: searchResultWidth)

            Divider()

            readerPane
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(palette.canvasBackground)
    }

    private var searchResultWidth: CGFloat {
        min(max(360, availableWidth * 0.36), 520)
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
                    onRequestLogin: model.presentLogin
                )
            } else {
                LibraryPlaceholderView(destination: model.destination)
            }
        }
        .toolbar {
            contentColumnTitleToolbarItem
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
            onSearch: { model.openSearch() }
        )
    }

    /// 内容列工具栏最左侧的「乾坤戒 v版本号」。
    @ToolbarContentBuilder
    private var contentColumnTitleToolbarItem: some ToolbarContent {
        if #available(macOS 26.0, *) {
            ToolbarItem(placement: .navigation) {
                MainWindowTitleLabel(onOpenVersionDetails: model.presentCurrentVersionDetails)
            }
            .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .navigation) {
                MainWindowTitleLabel(onOpenVersionDetails: model.presentCurrentVersionDetails)
            }
        }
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
            showAIGoldFiligree: model.settingsModel.showAIGoldFiligree,
            breadcrumbTitle: readerBreadcrumbTitle,
            inboxCount: model.libraryModel.count(for: .inbox) ?? 0,
            isFocusMode: isFocusMode,
            isCollectHistoryContext: model.destination == .collectHistory,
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

    @ToolbarContentBuilder
    private var rootToolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                model.toggleSearch()
            } label: {
                Label("搜索", systemImage: model.isSearchPresented ? "magnifyingglass.circle.fill" : "magnifyingglass")
            }
            .help(model.isSearchPresented ? "关闭搜索" : "搜索资料库")
        }
    }

    private func installMenuBarIfNeeded() {
        guard menuBarController == nil else { return }

        let controller = MenuBarController(
            appModel: model,
            shortcut: model.shortcutSettings.shortcut,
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

    private var destinationSelection: Binding<AppDestination> {
        Binding(
            get: { model.destination },
            set: { model.selectDestination($0) }
        )
    }
}

private struct SearchWorkspaceView: View {
    @Bindable var model: LibraryModel
    let selection: Binding<Int?>
    let onSelect: @MainActor (ArticleCard) -> Void
    let onClose: @MainActor () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            searchHeader

            Rectangle()
                .fill(QiankunjieColors.outline(for: colorScheme))
                .frame(height: 1)

            content
        }
        .background(QiankunjieColors.background(for: colorScheme))
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button {
                    onClose()
                } label: {
                    Label("返回", systemImage: "chevron.left")
                }
            }
        }
    }

    private var searchHeader: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(QiankunjieColors.onSurfaceVariant(for: colorScheme))

                TextField("搜索标题、来源、摘要或标签", text: $model.searchDraft)
                    .textFieldStyle(.plain)
                    .onSubmit(submit)
                    .accessibilityLabel("搜索关键词")

                if !model.searchDraft.isEmpty {
                    Button {
                        clear()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(QiankunjiePlainButtonStyle())
                    .help("清除搜索")
                }

                Button(action: submit) {
                    Image(systemName: "arrowtriangle.right.fill")
                }
                .buttonStyle(.borderless)
                .disabled(model.searchDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .help("搜索")
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(QiankunjieColors.surface(for: colorScheme))
            .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                    .strokeBorder(QiankunjieColors.outline(for: colorScheme))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(QiankunjieColors.surfaceVariant(for: colorScheme))
    }

    @ViewBuilder
    private var content: some View {
        if model.appliedSearchText.isEmpty {
            SearchStateView(
                title: "搜索资料库",
                systemImage: "magnifyingglass",
                message: "输入关键词后按回车搜索标题、来源、摘要、分类或标签。"
            )
        } else if model.isLoading {
            VStack(spacing: 10) {
                ProgressView()
                Text("正在搜索")
                    .qiankunjieFont(.bodyMedium)
                    .foregroundStyle(QiankunjieColors.onSurfaceVariant(for: colorScheme))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let errorMessage = model.errorMessage {
            SearchStateView(
                title: "搜索失败",
                systemImage: "exclamationmark.triangle",
                message: errorMessage
            )
        } else if model.articles.isEmpty {
            SearchStateView(
                title: "没有匹配的文章",
                systemImage: "doc.text.magnifyingglass",
                message: "试试更短的关键词，或检查拼写后重新搜索。"
            )
        } else {
            VStack(spacing: 0) {
                resultStatusBar

                Rectangle()
                    .fill(QiankunjieColors.outline(for: colorScheme))
                    .frame(height: 1)

                resultList
            }
        }
    }

    private var resultStatusBar: some View {
        HStack {
            Text(model.appliedSearchText.isEmpty ? "" : "搜索“\(model.appliedSearchText)”")
                .lineLimit(1)
                .truncationMode(.middle)

            Spacer(minLength: 12)

            if model.total > 0 {
                Text("共 \(model.total) 篇")
                    .monospacedDigit()
            }
        }
        .qiankunjieFont(.labelMedium)
        .foregroundStyle(QiankunjieColors.onSurfaceVariant(for: colorScheme))
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(QiankunjieColors.surfaceVariant(for: colorScheme))
    }

    private var resultList: some View {
        ThinScrollView {
            LazyVStack(spacing: 8) {
                ForEach(model.articles, id: \.id) { article in
                    SearchResultRow(
                        article: article,
                        isSelected: selection.wrappedValue == article.id,
                        onSelect: {
                            onSelect(article)
                        }
                    )
                }

                if model.canLoadMore {
                    Button {
                        Task {
                            await model.loadMore()
                        }
                    } label: {
                        HStack(spacing: 6) {
                            if model.isLoadingMore {
                                ProgressView()
                                    .controlSize(.small)
                            } else {
                                Image(systemName: "chevron.down.circle")
                            }
                            Text(model.isLoadingMore ? "正在加载" : "加载更多")
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(model.isLoadingMore)
                }

                if model.isLoadingMore, !model.canLoadMore {
                    ProgressView()
                        .controlSize(.small)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
    }

    private func submit() {
        model.submitSearch()
        Task {
            await model.load(reset: true)
        }
    }

    private func clear() {
        model.clearSearch()
        selection.wrappedValue = nil
    }
}

private struct SearchResultRow: View {
    let article: ArticleCard
    let isSelected: Bool
    let onSelect: () -> Void
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        Button(action: onSelect) {
            HStack(alignment: .top, spacing: 10) {
                SearchResultCoverView(article: article)

                VStack(alignment: .leading, spacing: 6) {
                    Text(article.title ?? "未命名文章")
                        .qiankunjieFont(.listTitle)
                        .foregroundStyle(palette.inkPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    if
                        let summary = article.aiSummary?
                            .trimmingCharacters(in: .whitespacesAndNewlines),
                        !summary.isEmpty
                    {
                        Text(summary)
                            .qiankunjieFont(.excerpt)
                            .foregroundStyle(palette.inkSecondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }

                    HStack(spacing: 8) {
                        ArticleSourceLabel(source: article.source)
                        if let date = article.createdAt ?? article.publishTime {
                            Label(date.formatted(.relative(presentation: .named)), systemImage: "clock")
                        }
                        DeepAnalysisRowBadge(summary: article.deepAnalysis)
                    }
                    .qiankunjieFont(.metaCaption)
                    .foregroundStyle(palette.inkMuted)
                    .lineLimit(1)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .background {
            RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                .fill(isSelected ? palette.elevatedSurface : Color.clear)
        }
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                    .strokeBorder(palette.hairlineStrong, lineWidth: 1)
                    .overlay(alignment: .leading) {
                        RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [palette.accentGold, palette.accentJade],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(width: 2.5)
                            .padding(.vertical, 7)
                    }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous))
    }
}

private struct SearchResultCoverView: View {
    let article: ArticleCard
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        ZStack {
            if
                let coverText = article.coverImage,
                let url = URL(string: coverText)
            {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                    default:
                        fallback
                    }
                }
            } else {
                fallback
            }
        }
        .frame(width: 56, height: 56)
        .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.thumbnail, style: .continuous))
        .accessibilityLabel("文章封面")
    }

    private var fallback: some View {
        ZStack {
            RoundedRectangle(cornerRadius: QiankunjieRadius.thumbnail, style: .continuous)
                .fill(palette.elevatedSurface)
                .overlay {
                    RoundedRectangle(cornerRadius: QiankunjieRadius.thumbnail, style: .continuous)
                        .strokeBorder(palette.hairline)
                }

            BrandAssetName.qiankunjieMark.image
                .resizable()
                .renderingMode(.template)
                .aspectRatio(contentMode: .fit)
                .padding(12)
                .opacity(0.55)
                .foregroundStyle(palette.accentGold.opacity(0.72))
        }
    }
}

private struct SearchStateView: View {
    let title: String
    let systemImage: String
    let message: String

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
        } description: {
            Text(message)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
    }
}

private struct GuestAccessView: View {
    let title: String
    let message: String
    let onLogin: () -> Void
    @Environment(\.colorScheme) private var colorScheme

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
        .background(QiankunjieColors.background(for: colorScheme))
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
