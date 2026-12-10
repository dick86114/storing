import Foundation
import Observation
import QiankunjieAuth
import QiankunjieCollect
import QiankunjieCore
import QiankunjieLibrary
import QiankunjieNetworking
import QiankunjieReader
import QiankunjieWeChat

enum AppDestination: String, CaseIterable, Hashable, Sendable {
    case inbox
    case favorites
    case archive
    case deepAnalysis
    case published
    case categories
    case collectHistory
    case admin
    case settings

    var title: String {
        switch self {
        case .inbox: "收件箱"
        case .favorites: "收藏"
        case .archive: "归档"
        case .deepAnalysis: "深度解析"
        case .published: "已发布"
        case .categories: "分类管理"
        case .collectHistory: "采集历史"
        case .admin: "管理员设置"
        case .settings: "设置"
        }
    }

    var systemImage: String {
        switch self {
        case .inbox: "tray"
        case .favorites: "star"
        case .archive: "archivebox"
        case .deepAnalysis: "sparkles"
        case .published: "globe.americas"
        case .categories: "folder"
        case .collectHistory: "clock"
        case .admin: "shield"
        case .settings: "gearshape"
        }
    }

    var libraryView: LibraryView? {
        switch self {
        case .inbox: .inbox
        case .favorites: .favorites
        case .archive: .archive
        case .published: .published
        case .deepAnalysis, .categories, .collectHistory, .admin, .settings: nil
        }
    }

    var requiresAuthentication: Bool {
        [.inbox, .favorites, .archive, .deepAnalysis, .categories, .admin].contains(self)
    }

    var isAdminOnly: Bool {
        self == .admin
    }

    static var sidebarDestinations: [AppDestination] {
        [.inbox, .favorites, .archive, .deepAnalysis, .published]
    }

    static func visibleUtilitySidebarDestinations(isAdmin: Bool) -> [AppDestination] {
        [.collectHistory, .settings]
    }

    /// 未选中用空心符号、选中用实心符号；两者成对，保证切换时图标一定变化。
    func selectedSystemImage(isSelected: Bool) -> String {
        guard isSelected else { return systemImage }
        return switch self {
        case .inbox: "tray.fill"
        case .favorites: "star.fill"
        case .archive: "archivebox.fill"
        case .deepAnalysis: "sparkles"
        case .published: "globe.americas.fill"
        case .categories: "folder.fill"
        case .collectHistory: "clock.fill"
        case .admin: "shield.fill"
        case .settings: "gearshape.fill"
        }
    }
}

enum SettingsTool: String, CaseIterable, Hashable, Identifiable, Sendable {
    case appearance
    case general
    case aiModel
    case categories
    case sync
    case update
    case admin

    var id: String { rawValue }

    var isAdminOnly: Bool {
        self == .admin
    }

    static func visibleTools(isAdmin: Bool) -> [SettingsTool] {
        allCases.filter { !$0.isAdminOnly || isAdmin }
    }

    var title: String {
        switch self {
        case .appearance: "外观与主题"
        case .general: "通用与快捷键"
        case .aiModel: "AI 模型与整理"
        case .categories: "分类管理"
        case .sync: "同步与缓存"
        case .update: "更新与关于"
        case .admin: "管理员"
        }
    }

    var systemImage: String {
        switch self {
        case .appearance: "sparkles"
        case .general: "keyboard"
        case .aiModel: "sparkles"
        case .categories: "square.grid.2x2"
        case .sync: "arrow.triangle.2.circlepath.icloud"
        case .update: "arrow.down.circle"
        case .admin: "shield"
        }
    }

    var subtitle: String {
        switch self {
        case .appearance: "双主题、明暗与质感"
        case .general: "快捷键、采集与账号"
        case .aiModel: "模型、整理与 MCP"
        case .categories: "归档分类与规则"
        case .sync: "缓存、设备与安全"
        case .update: "版本、更新与关于"
        case .admin: "用户、MCP 与回收站"
        }
    }
}

enum AdminSettingsTab: String, CaseIterable, Identifiable, Sendable {
    case users
    case mcp
    case trash

    var id: String { rawValue }

    var title: String {
        switch self {
        case .users: "用户管理"
        case .mcp: "MCP 管理"
        case .trash: "回收站"
        }
    }

    var systemImage: String {
        switch self {
        case .users: "person.3"
        case .mcp: "key.horizontal"
        case .trash: "trash"
        }
    }
}

@MainActor
@Observable
final class AppModel {
    let authModel: AuthModel
    let collectAPIClient: APIClient
    let readerAPIClient: APIClient
    let settingsModel: SettingsModel
    let shortcutSettings: GlobalShortcutSettings
    let readerPositionStore: any ReaderPositionStoring
    let readerArticleCache: any ReaderArticleCaching
    let readerWebCache: ReaderWebCache
    let categoryCatalog: CategoryCatalogModel
    private(set) var libraryModel: LibraryModel
    private(set) var collectModel: CollectModel
    let searchModel: LibraryModel
    let bulkExportService: BulkArticleExportService
    private var weChatImportCoordinator: WeChatImportCoordinator?
    private var categoryCatalogRefreshTask: Task<Void, Never>?

    var user: AuthenticatedUser?
    var destination: AppDestination = .published
    private(set) var selectedCategoryID: Int?

    /// 用户是否在当前会话里主动指定过要打开的页面。
    /// 启动阶段会异步恢复登录状态，如果不区分这一点，菜单栏打开设置后
    /// 会被恢复流程重新拽回首页。
    private var hasExplicitDestinationSelection = false
    var selectedArticleID: Int?
    var selectedReaderSelection: ReaderSelection?
    private var selectedFailedCollectJobID: Int?

    var selectedFailedCollectJob: CollectJob? {
        guard destination == .collectHistory, let user,
              collectModel.userID == user.id, let selectedFailedCollectJobID
        else { return nil }
        return collectModel.jobs.first { $0.id == selectedFailedCollectJobID && $0.status == "failed" }
    }
    var isLoginPresented = false
    var isCommandPalettePresented = false
    private var hasStarted = false
    private(set) var isFocusMode = false
    private(set) var updateCheckRequestID = 0
    private(set) var knownDeepAnalysisCount: Int?
    private var knownDeepAnalysisArticleIDs: Set<Int> = []

    init(
        authModel: AuthModel = AuthModel(repository: AuthRepository()),
        libraryModel: LibraryModel? = nil,
        collectRepository: (any CollectServicing)? = nil,
        shortcutDefaults: UserDefaults = .standard,
        readerPositionStore: any ReaderPositionStoring = ReaderPositionStore(),
        readerArticleCache: any ReaderArticleCaching = ReaderArticleCache(),
        readerWebCache: ReaderWebCache = ReaderWebCache(),
        categoryCatalog: CategoryCatalogModel? = nil
    ) {
        self.authModel = authModel
        self.categoryCatalog = categoryCatalog ?? CategoryCatalogModel(
            service: CategoryCatalogService(
                client: ManagementAPIClient(repository: authModel.repository)
            ),
            recentStore: CategoryRecentStore()
        )
        if let libraryModel {
            self.libraryModel = libraryModel
        } else {
            self.libraryModel = LibraryModel(
                repository: LibraryRepository(
                    apiClient: APIClient(tokenProvider: authModel.repository)
                ),
                cache: (try? LibraryCache()) ?? EmptyLibraryCache()
            )
        }
        let collectAPIClient = APIClient(tokenProvider: authModel.repository)
        self.collectAPIClient = collectAPIClient
        self.readerAPIClient = APIClient(tokenProvider: authModel.repository)
        self.bulkExportService = BulkArticleExportService(tokenProvider: authModel.repository)
        let bulkExportService = self.bulkExportService
        let bulkObsidianService = BulkObsidianExportService(
            apiClient: readerAPIClient
        )
        self.searchModel = LibraryModel(
            repository: LibraryRepository(
                apiClient: APIClient(tokenProvider: authModel.repository)
            ),
            cache: EmptyLibraryCache()
        )
        self.shortcutSettings = GlobalShortcutSettings(defaults: shortcutDefaults)
        self.readerPositionStore = readerPositionStore
        self.readerArticleCache = readerArticleCache
        self.readerWebCache = readerWebCache
        let settingsModel = SettingsModel(
            authModel: authModel,
            appearanceDefaults: shortcutDefaults
        )
        self.settingsModel = settingsModel
        self.collectModel = CollectModel(
            repository: collectRepository ?? CollectRepository(
                apiClient: collectAPIClient
            ),
            userID: authModel.user?.id
        )
        collectModel.onArticleImported = { [weak self] _ in
            self?.refreshInboxAfterArticleImport()
        }
        collectModel.onJobsChanged = { [weak self] in
            self?.synchronizeSelectedFailedCollectJob()
        }
        self.libraryModel.bulkExportHandler = { job in
            let finishedJob = try await bulkExportService.poll(jobID: job.id)
            return try await bulkExportService.save(finishedJob)
        }
        self.libraryModel.bulkObsidianHandler = { articleIDs, destinationURL in
            let summary = try await bulkObsidianService.export(
                articleIDs: articleIDs,
                destinationURL: destinationURL
            )
            return NativeBulkResult(
                requestedCount: articleIDs.count,
                succeededCount: summary.succeededIDs.count,
                skippedCount: 0,
                failedCount: summary.failures.count,
                issues: summary.failures.map {
                    ArticleBulkIssue(articleID: $0.articleID, code: "EXPORT_FAILED", message: $0.message)
                }
            )
        }
        self.libraryModel.onCatalogAffectingChange = { [weak self] in
            self?.scheduleCategoryCatalogRefresh()
        }

        settingsModel.onUserStateCleared = { [weak self] in
            await self?.synchronizeWithAuthentication()
        }
        self.categoryCatalog.onCategoriesChanged = { [weak self] in
            self?.validateSelectedCategory()
        }
    }

    var isAuthenticated: Bool {
        user != nil
    }

    var hasUnresolvedFailedCollectJobs: Bool {
        guard isAuthenticated, collectModel.userID == user?.id else { return false }
        return Self.hasUnresolvedFailedJobs(
            collectModel.jobs,
            mutatingJobIDs: collectModel.mutatingJobIDs
        )
    }

    static func hasUnresolvedFailedJobs(
        _ jobs: [CollectJob],
        mutatingJobIDs: Set<Int> = []
    ) -> Bool {
        var latestByURL: [String: CollectJob] = [:]
        for job in jobs {
            let key = job.normalizedURL.isEmpty ? job.url : job.normalizedURL
            if let existing = latestByURL[key] {
                let existingDate = existing.updatedAt ?? existing.createdAt ?? .distantPast
                let jobDate = job.updatedAt ?? job.createdAt ?? .distantPast
                if jobDate > existingDate || (jobDate == existingDate && job.id > existing.id) {
                    latestByURL[key] = job
                }
            } else {
                latestByURL[key] = job
            }
        }
        return latestByURL.values.contains { job in
            job.status == "failed" && !mutatingJobIDs.contains(job.id)
        }
    }

    /// 在加载或切换栏目时保持上次已知的深度解析数量，避免闪烁归零。
    func syncDeepAnalysisSidebarCount() {
        guard isAuthenticated else {
            knownDeepAnalysisArticleIDs = []
            knownDeepAnalysisCount = nil
            return
        }
        guard
            !libraryModel.isLoading,
            libraryModel.view == .inbox,
            libraryModel.appliedSearchText.isEmpty,
            libraryModel.categoryId == nil,
            libraryModel.source == nil,
            libraryModel.errorMessage == nil
        else {
            return
        }

        let loadedIDs = Set(libraryModel.articles.map(\.id))
        let deepIDsInPage = Set(libraryModel.articles.filter(\.hasDeepAnalysisEntry).map(\.id))
        if libraryModel.page >= max(1, libraryModel.totalPages) {
            knownDeepAnalysisArticleIDs = deepIDsInPage
        } else {
            knownDeepAnalysisArticleIDs.subtract(loadedIDs)
            knownDeepAnalysisArticleIDs.formUnion(deepIDsInPage)
        }
        knownDeepAnalysisCount = knownDeepAnalysisArticleIDs.count
    }

    func start() async {
        // 主窗口关闭后可再次打开：重开时仍刷新登录态，但不重置当前浏览页与目的地。
        let isRelaunch = hasStarted
        hasStarted = true
        if weChatImportCoordinator == nil {
            weChatImportCoordinator = WeChatImportCoordinator(
                repository: WeChatImportRepository(apiClient: collectAPIClient),
                isAuthenticated: { [weak self] in self?.user != nil },
                onImported: { [weak self] _ in
                    await self?.libraryModel.load(reset: true)
                }
            )
            weChatImportCoordinator?.start()
        }
        await authModel.restore()
        await synchronizeWithAuthentication(preservingNavigation: isRelaunch)
        UpdateCompletionNoticeWindowController.shared.presentPendingUpdateCompletionNoticeIfNeeded(
            themeStyle: settingsModel.themeStyle
        )
    }

    func didAuthenticate() {
        isLoginPresented = false
        hasExplicitDestinationSelection = false
        Task {
            await synchronizeWithAuthentication()
        }
    }

    func didLogout() async {
        await settingsModel.logout()
        isLoginPresented = false
        hasExplicitDestinationSelection = false
    }

    func presentLogin() {
        authModel.clearError()
        isLoginPresented = true
    }

    func dismissLogin() {
        isLoginPresented = false
    }

    func requestUpdateCheck() {
        updateCheckRequestID += 1
    }

    func presentCurrentVersionDetails() {
        UpdateCompletionNoticeWindowController.shared.presentCurrentVersion(
            themeStyle: settingsModel.themeStyle
        )
    }

    func toggleSearch() {
        if isCommandPalettePresented {
            closeSearch()
        } else {
            openSearch()
        }
    }

    /// ⌘K 是叠加在现有工作区上的 Spotlight 浮窗，不销毁当前阅读上下文。
    func openSearch() {
        isCommandPalettePresented = true
    }

    func closeSearch() {
        isCommandPalettePresented = false
    }

    /// 选择搜索结果后只关闭浮窗，保留刚选中的阅读器。
    func dismissCommandPalette() {
        isCommandPalettePresented = false
    }

    func selectAdjacentArticle(offset: Int) {
        let articles = libraryModel.articles
        guard !articles.isEmpty else { return }

        guard
            let selectedArticleID,
            let index = articles.firstIndex(where: { $0.id == selectedArticleID })
        else {
            selectArticle(articles.first?.id)
            return
        }

        let nextIndex = min(max(index + offset, 0), articles.count - 1)
        guard nextIndex != index else { return }
        selectArticle(articles[nextIndex].id)
    }

    func toggleFocusMode() {
        guard selectedArticleID != nil else { return }
        isFocusMode.toggle()
    }

    func setFocusMode(_ enabled: Bool) {
        isFocusMode = enabled && selectedArticleID != nil
    }

    func toggleThemeStyle() {
        settingsModel.setThemeStyle(
            settingsModel.themeStyle == .classicJade ? .obsidianGold : .classicJade
        )
    }

    func toggleAppearanceMode() {
        settingsModel.setAppearance(
            settingsModel.resolvedColorScheme == .dark ? .light : .dark
        )
    }

    /// 侧栏搜索会取消分类筛选，必须与共享导航状态一起清空分类 ID。
    func submitLibrarySearch() {
        selectedCategoryID = nil
        libraryModel.submitSearch()
    }

    /// 清除搜索时保持侧栏、工具栏和列表的分类状态一致。
    func clearLibrarySearch() {
        if libraryModel.isSearching {
            selectedCategoryID = nil
        }
        libraryModel.clearSearch()
    }

    /// 普通资料库变更只刷新文章列表，避免收藏、改名等无关操作触发分类刷新。
    func handleLibraryDidChange() {
        Task {
            await libraryModel.load(reset: true)
        }
    }

    /// 归档、分类和 AI 归类完成会改变分类数量，此时才刷新侧栏目录。
    func handleCategoryCatalogAffectingChange() {
        scheduleCategoryCatalogRefresh()
        Task {
            await libraryModel.load(reset: true)
        }
    }

    func selectSearchArticle(_ article: ArticleCard) {
        selectedArticleID = article.id
        selectedReaderSelection = ReaderSelection(
            articleID: article.id,
            publicID: article.publicID,
            isGuest: !isAuthenticated,
            expectedCreatedAt: article.createdAt
        )
    }

    func selectDestination(_ destination: AppDestination) {
        if destination.isAdminOnly, user?.role != "admin" {
            return
        }

        // 侧栏主栏目始终代表全部内容；从分类筛选进入归档主行时也要立即回到全部归档。
        let hadSelectedCategory = selectedCategoryID != nil
        selectedCategoryID = nil
        guard destination != self.destination else {
            if destination == .archive, hadSelectedCategory {
                libraryModel.selectCategory(nil)
                Task {
                    await libraryModel.load(reset: true)
                }
            } else if
                let view = destination.libraryView,
                libraryModel.isSearching
            {
                libraryModel.clearSearch()
                Task {
                    await libraryModel.load(reset: true)
                }
            }
            return
        }

        self.destination = destination
        hasExplicitDestinationSelection = true
        selectArticle(nil)
        if destination == .collectHistory {
            Task {
                await collectModel.refreshJobs()
            }
        } else if let view = destination.libraryView {
            libraryModel.select(view: view)
            if isAuthenticated || view == .published {
                Task {
                    await libraryModel.load(reset: true)
                }
            }
        } else if destination == .deepAnalysis {
            // 后端暂无“已生成深度报告”列表视图，这里以收件箱为数据源做本地筛选视图。
            libraryModel.select(view: .inbox)
            if isAuthenticated {
                Task {
                    await libraryModel.load(reset: true)
                }
            }
        }
    }

    func selectCategory(_ categoryID: Int?) {
        if let categoryID,
           !categoryCatalog.activeCategories.contains(where: { $0.id == categoryID }) {
            return
        }

        destination = .archive
        selectedCategoryID = categoryID
        hasExplicitDestinationSelection = true
        selectArticle(nil)
        libraryModel.select(view: .archive)
        libraryModel.selectCategory(categoryID)
        Task {
            await libraryModel.load(reset: true)
        }
    }

    /// 轻量创建只负责产生分类，导航由表单成功回调完成，避免取消后仍被跳转。
    func createCategory(_ draft: CategoryDraft) async throws -> ArticleCategory {
        try await categoryCatalog.create(draft)
    }

    func createCategoryAndSelect(_ draft: CategoryDraft) async -> ArticleCategory? {
        guard categoryCatalog.hasLoadedCatalog else {
            categoryCatalog.presentError("分类目录尚未加载完成，请稍后重试")
            return nil
        }
        guard !categoryCatalog.isLoading else {
            categoryCatalog.presentError("分类目录正在加载，请稍后重试")
            return nil
        }
        guard !categoryCatalog.isMutating else {
            categoryCatalog.presentError("分类目录正在处理其他操作，请稍后再试")
            return nil
        }

        let 发起用户ID = categoryCatalog.userID

        do {
            let category = try await categoryCatalog.create(draft)
            guard categoryCatalog.userID == 发起用户ID else {
                return nil
            }
            selectCategory(category.id)
            guard selectedCategoryID == category.id else {
                categoryCatalog.presentError("分类已创建，但无法进入新分类，请稍后重试")
                return nil
            }
            return category
        } catch {
            guard categoryCatalog.userID == 发起用户ID else {
                return nil
            }
            if categoryCatalog.errorMessage == nil {
                categoryCatalog.presentError(managementErrorMessage(for: error))
            }
            return nil
        }
    }

    func validateSelectedCategory() {
        guard let selectedCategoryID else { return }
        guard !categoryCatalog.activeCategories.contains(where: { $0.id == selectedCategoryID }) else {
            return
        }

        self.selectedCategoryID = nil
        guard destination == .archive else { return }
        if libraryModel.view != .archive {
            libraryModel.select(view: .archive)
        }
        libraryModel.selectCategory(nil)
        Task {
            await libraryModel.load(reset: true)
        }
    }

    func selectArticle(_ articleID: Int?) {
        selectedFailedCollectJobID = nil
        selectedArticleID = articleID
        guard let articleID else {
            selectedReaderSelection = nil
            isFocusMode = false
            return
        }

        let article = libraryModel.articles.first { $0.id == articleID }
        selectedReaderSelection = ReaderSelection(
            articleID: articleID,
            publicID: article?.publicID,
            isGuest: !isAuthenticated,
            expectedCreatedAt: article?.createdAt
        )
    }

    func closeArticle() {
        selectArticle(nil)
    }

    func selectCollectHistoryJob(_ job: CollectJob) {
        guard destination == .collectHistory, let user, collectModel.userID == user.id else { return }
        if job.status == "failed" {
            selectArticle(nil)
            selectedFailedCollectJobID = job.id
        } else {
            openCollectArticle(job)
        }
    }

    private func synchronizeSelectedFailedCollectJob() {
        guard selectedFailedCollectJobID != nil, selectedFailedCollectJob == nil else { return }
        selectedFailedCollectJobID = nil
    }

    func closeCollectFailureDetail() {
        selectedFailedCollectJobID = nil
    }

    func openCollectArticle(_ job: CollectJob) {
        guard
            isAuthenticated,
            let articleID = job.articleId
        else {
            return
        }

        selectedFailedCollectJobID = nil
        selectedArticleID = articleID
        selectedReaderSelection = ReaderSelection(
            articleID: articleID,
            publicID: nil,
            isGuest: false
        )
    }

    private func synchronizeWithAuthentication(preservingNavigation: Bool = false) async {
        let previousLibraryUserID = libraryModel.userID
        user = authModel.user
        if !preservingNavigation {
            selectedCategoryID = nil
            selectArticle(nil)
            isCommandPalettePresented = false
            if !hasExplicitDestinationSelection {
                destination = user == nil ? .published : .inbox
            }
        }
        knownDeepAnalysisArticleIDs = []
        knownDeepAnalysisCount = nil
        searchModel.prepareUser(
            userID: user?.id,
            view: .inbox
        )
        readerPositionStore.prepareUser(userID: user?.id)
        libraryModel.prepareUser(
            userID: user?.id,
            view: destination.libraryView ?? .published
        )
        categoryCatalogRefreshTask?.cancel()
        categoryCatalogRefreshTask = nil
        categoryCatalog.prepareUser(userID: user?.id)
        collectModel.prepareUser(userID: user?.id)
        weChatImportCoordinator?.processPendingBatches()
        if previousLibraryUserID != user?.id {
            await libraryModel.clearUserScope(userID: previousLibraryUserID)
        }
        if isAuthenticated {
            await categoryCatalog.load()
        }
        await libraryModel.load(reset: true)
        syncDeepAnalysisSidebarCount()
    }

    private func refreshInboxAfterArticleImport() {
        // 采集可能从菜单栏浮窗发起，此时主窗口未必停在收件箱；
        // 仍要刷新资料库，确保侧栏收件箱计数与新文章一起更新。
        Task {
            await libraryModel.load(reset: true)
        }
    }

    private func scheduleCategoryCatalogRefresh() {
        let expectedUserID = categoryCatalog.userID
        categoryCatalogRefreshTask?.cancel()
        categoryCatalogRefreshTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(200))
            guard
                !Task.isCancelled,
                let self,
                self.categoryCatalog.userID == expectedUserID
            else {
                return
            }
            await self.categoryCatalog.load()
            self.categoryCatalogRefreshTask = nil
        }
    }
}
