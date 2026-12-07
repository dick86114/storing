import Foundation
import QiankunjieAuth
import QiankunjieCore
import QiankunjieLibrary
import QiankunjieReader
import Testing
@testable import QiankunjieMac

@MainActor
struct AppModelTests {
    @Test func 游客保留主外壳且登录流程默认关闭() {
        let model = AppModel.fixture(
            user: nil,
            destination: .published,
            selectedArticleID: nil
        )

        #expect(model.destination == .published)
        #expect(!model.isLoginPresented)

        model.presentLogin()

        #expect(model.isLoginPresented)
    }

    @Test func 打开登录框会清理启动恢复遗留错误() async throws {
        let authModel = AuthModel(
            repository: AuthRepository(
                client: 固定错误认证客户端(error: .contentUnavailable),
                store: 空会话存储(tokens: .fixture())
            )
        )
        await authModel.restore()
        #expect(authModel.errorMessage == "请求的内容暂时不可用")

        let model = AppModel(authModel: authModel)

        model.presentLogin()

        #expect(model.authModel.errorMessage == nil)
    }

    @Test func 启动同步不会把用户主动打开的设置页拽回首页() async {
        let model = AppModel.fixture(
            user: nil,
            destination: .published,
            selectedArticleID: nil
        )

        // 模拟菜单栏打开设置：导航已指定，但登录恢复还在异步进行。
        model.selectDestination(.settings)
        await model.start()

        #expect(model.destination == .settings)
    }

    @Test func 游客可以打开设置界面() {
        let model = AppModel.fixture(
            user: nil,
            destination: .published,
            selectedArticleID: nil
        )

        model.selectDestination(.settings)

        #expect(model.destination == .settings)
        #expect(!model.isLoginPresented)
    }

    @Test func 菜单检测更新会递增更新检查请求() {
        let model = AppModel.fixture(
            user: nil,
            destination: .published,
            selectedArticleID: nil
        )

        #expect(model.updateCheckRequestID == 0)
        model.requestUpdateCheck()
        model.requestUpdateCheck()

        #expect(model.updateCheckRequestID == 2)
    }

    @Test func 游客可以打开受限资料库并由界面引导登录() async {
        let repository = 模拟资料库仓库()
        let model = AppModel.fixture(
            user: nil,
            destination: .published,
            selectedArticleID: nil,
            libraryRepository: repository
        )

        model.selectDestination(.inbox)

        #expect(model.destination == .inbox)
        #expect(model.destination.requiresAuthentication)
        #expect(!model.isLoginPresented)
        let requestedPageCount = await repository.loadRequestCount()
        #expect(requestedPageCount == 0)
    }

    @Test func 游客取消登录不改变游客目的地() {
        let model = AppModel.fixture(
            user: nil,
            destination: .published,
            selectedArticleID: nil
        )

        model.presentLogin()
        model.dismissLogin()

        #expect(model.destination == .published)
        #expect(!model.isLoginPresented)
    }

    @Test func 登录成功关闭登录流程并进入收件箱() async {
        let authModel = AuthModel(
            repository: AuthRepository(
                client: 无操作认证客户端(loginUser: .fixture(id: 9)),
                store: 空会话存储()
            )
        )
        let model = AppModel(
            authModel: authModel,
            libraryModel: LibraryModel(
                repository: 模拟资料库仓库(),
                cache: EmptyLibraryCache()
            )
        )

        model.presentLogin()
        let succeeded = await authModel.login(
            username: "admin",
            password: "test-only-password",
            device: .fixture()
        )
        model.didAuthenticate()
        while model.libraryModel.isLoading {
            await Task.yield()
        }

        #expect(succeeded)
        #expect(!model.isLoginPresented)
        #expect(model.destination == .inbox)
    }

    @Test func 退出登录清理用户相关选择和导航() async {
        let model = AppModel.fixture(
            user: .fixture(id: 9),
            destination: .archive,
            selectedArticleID: 42
        )

        await model.didLogout()

        #expect(model.user == nil)
        #expect(model.destination == .published)
        #expect(model.selectedArticleID == nil)
    }

    @Test func 导航包含管理员设置但不进入资料库侧栏() {
        #expect(
            AppDestination.allCases == [
                .inbox, .favorites, .archive, .deepAnalysis, .published,
                .categories, .collectHistory, .admin, .settings,
            ]
        )
        #expect(AppDestination.admin.isAdminOnly)
        #expect(AppDestination.settings.title == "设置")
        #expect(AppDestination.categories.title == "分类管理")
        #expect(AppDestination.collectHistory.title == "采集历史")
        #expect(AppDestination.admin.title == "管理员设置")
    }

    @Test func 侧栏主菜单只显示资料库栏目() {
        #expect(
            AppDestination.sidebarDestinations
                == [.inbox, .favorites, .archive, .deepAnalysis, .published]
        )
        #expect(AppDestination.utilitySidebarDestinations == [.collectHistory, .settings])
        #expect(AppDestination.visibleUtilitySidebarDestinations(isAdmin: false) == [.collectHistory, .settings])
        #expect(
            AppDestination.visibleUtilitySidebarDestinations(isAdmin: true)
                == [.collectHistory, .settings]
        )
    }

    @Test func 深度解析栏目复用收件箱作为本地筛选数据源() {
        let model = AppModel.fixture(
            user: AuthenticatedUser(id: 9, username: "local", role: "user", status: "active"),
            destination: .inbox,
            selectedArticleID: nil
        )

        model.selectDestination(.deepAnalysis)

        #expect(model.destination == .deepAnalysis)
        #expect(model.libraryModel.view == .inbox)
        #expect(model.destination.requiresAuthentication)
    }

    @Test func 侧栏选中状态使用实心图标() {
        #expect(AppDestination.inbox.selectedSystemImage(isSelected: false) == "tray")
        #expect(AppDestination.inbox.selectedSystemImage(isSelected: true) == "tray.fill")
        #expect(AppDestination.categories.selectedSystemImage(isSelected: true) == "folder.fill")
        // 常用功能两项目前也要能区分空心/实心。
        #expect(AppDestination.admin.selectedSystemImage(isSelected: false) == "shield")
        #expect(AppDestination.admin.selectedSystemImage(isSelected: true) == "shield.fill")
        #expect(AppDestination.collectHistory.selectedSystemImage(isSelected: false) == "clock")
        #expect(AppDestination.collectHistory.selectedSystemImage(isSelected: true) == "clock.fill")
    }

    @Test func 专注模式只在有选中文章时生效并随关闭文章重置() {
        let model = AppModel.fixture(
            user: .fixture(id: 9),
            destination: .inbox,
            selectedArticleID: 42
        )

        model.toggleFocusMode()
        #expect(model.isFocusMode)

        model.closeArticle()
        #expect(!model.isFocusMode)

        model.toggleFocusMode()
        #expect(!model.isFocusMode)
    }

    @Test func 普通设置按固定顺序提供横排标签页() {
        #expect(
            SettingsTool.allCases == [
                .appearance, .general, .aiModel, .categories, .sync, .update, .admin,
            ]
        )
        #expect(
            SettingsTool.allCases.map(\.title) == [
                "外观与主题", "通用与快捷键", "AI 模型与整理",
                "分类管理", "同步与缓存", "更新与关于", "管理员",
            ]
        )
        #expect(
            SettingsTool.visibleTools(isAdmin: false) == [
                .appearance, .general, .aiModel, .categories, .sync, .update,
            ]
        )
        #expect(
            SettingsTool.visibleTools(isAdmin: true) == [
                .appearance, .general, .aiModel, .categories, .sync, .update, .admin,
            ]
        )
    }

    @Test func 采集历史失败红点只在存在未恢复的最新失败任务时显示() throws {
        func makeJob(
            id: Int,
            url: String = "https://example.com/post",
            status: String,
            updatedAt: String
        ) throws -> CollectJob {
            let payload: [String: Any] = [
                "id": id,
                "url": url,
                "normalizedUrl": url,
                "status": status,
                "stage": status,
                "createdAt": updatedAt,
                "updatedAt": updatedAt,
            ]
            return try JSONDecoder.qiankunjie.decode(
                CollectJob.self,
                from: JSONSerialization.data(withJSONObject: payload)
            )
        }

        let failed = try makeJob(id: 1, status: "failed", updatedAt: "2026-12-01T10:00:00Z")
        let recovered = try makeJob(id: 2, status: "completed", updatedAt: "2026-12-01T10:05:00Z")

        #expect(AppModel.hasUnresolvedFailedJobs([failed]))
        #expect(!AppModel.hasUnresolvedFailedJobs([failed], mutatingJobIDs: [1]))
        #expect(!AppModel.hasUnresolvedFailedJobs([failed, recovered]))
    }

    @Test func 管理员设置按固定顺序提供用户与MCP管理() {
        #expect(AdminSettingsTab.allCases == [.users, .mcp, .trash])
        #expect(AdminSettingsTab.allCases.map(\.title) == ["用户管理", "MCP 管理", "回收站"])
    }

    @Test func 仅管理员账号可以打开管理员设置() {
        let adminModel = AppModel.fixture(
            user: .fixture(id: 1, role: "admin"),
            destination: .published,
            selectedArticleID: nil
        )
        adminModel.selectDestination(.admin)
        #expect(adminModel.destination == .admin)

        let regularModel = AppModel.fixture(
            user: .fixture(id: 2, role: "user"),
            destination: .published,
            selectedArticleID: nil
        )
        regularModel.selectDestination(.admin)
        #expect(regularModel.destination == .published)
    }

    @Test func 命令浮窗叠加打开并保留当前阅读上下文() {
        let model = AppModel.fixture(
            user: .fixture(id: 9),
            destination: .archive,
            selectedArticleID: 42
        )

        model.openSearch()

        #expect(model.isSearchPresented)
        #expect(model.isCommandPalettePresented)
        #expect(model.destination == .archive)
        #expect(model.selectedArticleID == 42)

        model.closeSearch()

        #expect(!model.isSearchPresented)
        #expect(!model.isCommandPalettePresented)
        #expect(model.destination == .archive)
        #expect(model.selectedArticleID == 42)
    }

    @Test func 搜索结果选择后加载右侧阅读器() {
        let model = AppModel.fixture(
            user: .fixture(id: 9),
            destination: .inbox,
            selectedArticleID: nil
        )

        let article = ArticleCard(id: 88, title: "搜索结果", publicID: "public-88")
        model.selectSearchArticle(article)

        #expect(model.selectedArticleID == 88)
        #expect(model.selectedReaderSelection?.articleID == 88)
        #expect(model.selectedReaderSelection?.publicID == "public-88")
        #expect(model.selectedReaderSelection?.isGuest == false)
    }

    @Test func 资料库目的地同步筛选状态并重置文章选择() {
        let model = AppModel.fixture(
            user: .fixture(id: 9),
            destination: .inbox,
            selectedArticleID: 42,
            libraryRepository: 模拟资料库仓库(),
            libraryCache: EmptyLibraryCache()
        )

        model.selectDestination(.archive)

        #expect(model.libraryModel.view == .archive)
        #expect(model.libraryModel.sort == .archived)
        #expect(model.libraryModel.userID == 9)
        #expect(model.selectedArticleID == nil)
    }

    @Test func 退出登录清理用户缓存并切换游客资料库() async throws {
        let suiteName = "reader-position-app-model-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let readerPositionStore = ReaderPositionStore(defaults: defaults, userID: 9)
        readerPositionStore.save(Data("old-user".utf8), articleID: 42)
        let cache = 内存资料库缓存()
        try await cache.save(
            ArticleListPage(
                articles: [ArticleCard(id: 42)],
                total: 1,
                page: 1,
                perPage: 20,
                totalPages: 1
            ),
            scope: LibraryCacheScope(
                userID: 9,
                view: .inbox,
                searchText: "",
                sort: .collected,
                order: .desc,
                source: nil,
                categoryId: nil,
                page: 1,
                perPage: 20
            )
        )
        let model = AppModel.fixture(
            user: .fixture(id: 9),
            destination: .inbox,
            selectedArticleID: 42,
            libraryRepository: 模拟资料库仓库(),
            libraryCache: cache,
            readerPositionStore: readerPositionStore
        )

        await model.didLogout()

        #expect(model.user == nil)
        #expect(model.destination == .published)
        #expect(model.libraryModel.userID == nil)
        #expect(model.libraryModel.view == .published)
        #expect(readerPositionStore.readingState(articleID: 42) == nil)
        #expect(try await cache.load(
            scope: LibraryCacheScope(
                userID: 9,
                view: .inbox,
                searchText: "",
                sort: .collected,
                order: .desc,
                source: nil,
                categoryId: nil,
                page: 1,
                perPage: 20
            )
        ) == nil)
    }

    @Test func 登录回调立即关闭流程不等待资料库请求() async throws {
        let authModel = AuthModel(
            repository: AuthRepository(
                client: 无操作认证客户端(loginUser: .fixture(id: 9)),
                store: 空会话存储()
            )
        )
        let repository = 模拟资料库仓库()
        let model = AppModel(
            authModel: authModel,
            libraryModel: LibraryModel(
                repository: repository,
                cache: EmptyLibraryCache()
            )
        )
        let succeeded = await authModel.login(
            username: "admin",
            password: "test-only-password",
            device: .fixture()
        )
        await repository.holdNextLoad()
        model.presentLogin()

        model.didAuthenticate()

        #expect(succeeded)
        #expect(!model.isLoginPresented)
        await repository.waitForRequests(count: 1)
        #expect(!model.isLoginPresented)

        await repository.resumeHeldLoad(
            with: .success(
                ArticleListPage(
                    articles: [ArticleCard(id: 91)],
                    total: 1,
                    page: 1,
                    perPage: 20,
                    totalPages: 1
                )
            )
        )
        while model.libraryModel.isLoading {
            await Task.yield()
        }
        #expect(model.libraryModel.articles.map(\.id) == [91])
    }

    @Test func 退出登录等待清理时旧请求不能写回游客界面() async throws {
        let cache = 可阻塞资料库缓存()
        let repository = 模拟资料库仓库()
        let model = AppModel.fixture(
            user: .fixture(id: 9),
            destination: .inbox,
            selectedArticleID: 42,
            libraryRepository: repository,
            libraryCache: cache
        )
        await repository.holdNextLoad()
        let oldLoad = Task {
            await model.libraryModel.load(reset: true)
        }
        await repository.waitForRequests(count: 1)

        let logout = Task {
            await model.didLogout()
        }
        await cache.waitForClearRequest()
        await repository.resumeHeldLoad(
            with: .success(
                ArticleListPage(
                    articles: [ArticleCard(id: 90)],
                    total: 1,
                    page: 1,
                    perPage: 20,
                    totalPages: 1
                )
            )
        )
        _ = await oldLoad.value

        #expect(model.libraryModel.articles.isEmpty)

        await cache.finishClear()
        await logout.value

        #expect(model.user == nil)
        #expect(model.libraryModel.userID == nil)
        #expect(model.libraryModel.view == .published)
    }

    @Test func 手动分类分类失效映射并保留服务端消息() {
        let outcome = BulkCategoryOutcomeMapper.outcome(
            result: NativeBulkResult(
                requestedCount: 1,
                succeededCount: 0,
                skippedCount: 0,
                failedCount: 1,
                issues: []
            ),
            error: .categoryUnavailable(message: "分类已停用，不能用于归类"),
            operation: .manual
        )

        #expect(outcome == .categoryUnavailable(message: "分类已停用，不能用于归类"))
    }

    @Test func 手动分类文章失效仍映射为内容失效() {
        let result = NativeBulkResult(
            requestedCount: 1,
            succeededCount: 0,
            skippedCount: 0,
            failedCount: 1,
            issues: [
                ArticleBulkIssue(
                    articleID: 7,
                    code: "CONTENT_UNAVAILABLE",
                    message: "文章不存在或无权访问"
                )
            ]
        )

        let outcome = BulkCategoryOutcomeMapper.outcome(
            result: result,
            error: .contentUnavailable,
            operation: .manual
        )

        #expect(outcome == .contentUnavailable(message: "文章不存在或无权访问"))
    }

    @Test func AI分类无成功项时返回失败并保留文章消息() throws {
        let result = NativeBulkResult(from: ArticleBulkAIResult(
            requestedCount: 1,
            queuedIDs: [],
            alreadyQueuedIDs: [],
            failed: [
                ArticleBulkIssue(
                    articleID: 7,
                    code: "CONTENT_UNAVAILABLE",
                    message: "请求的文章不可用"
                )
            ]
        ))

        let outcome = BulkCategoryOutcomeMapper.outcome(
            result: result,
            error: nil,
            operation: .ai
        )

        let 失败消息: String? = {
            guard case let .failure(message) = outcome else { return nil }
            return message
        }()
        let 消息 = try #require(失败消息)

        #expect(消息.contains("成功 0 篇"))
        #expect(消息.contains("失败 1 篇"))
        #expect(消息.contains("请求的文章不可用"))
    }

    @Test func 批量分类部分成功结果保留计数与失败原因() throws {
        let result = NativeBulkResult(from: ArticleBulkAIResult(
            requestedCount: 3,
            queuedIDs: [7],
            alreadyQueuedIDs: [8],
            failed: [
                ArticleBulkIssue(
                    articleID: 9,
                    code: "NOT_FOUND",
                    message: "文章不存在"
                ),
            ]
        ))

        let outcome = BulkCategoryOutcomeMapper.outcome(
            result: result,
            error: nil,
            operation: .manual
        )
        let partial: (
            succeededCount: Int,
            skippedCount: Int,
            failedCount: Int,
            message: String
        )? = {
            guard case let .partial(succeededCount, skippedCount, failedCount, message) = outcome else {
                return nil
            }
            return (succeededCount, skippedCount, failedCount, message)
        }()
        let values = try #require(partial)

        #expect(values.succeededCount == 1)
        #expect(values.skippedCount == 1)
        #expect(values.failedCount == 1)
        #expect(values.message.contains("成功 1 篇"))
        #expect(values.message.contains("跳过 1 篇"))
        #expect(values.message.contains("失败 1 篇"))
        #expect(values.message.contains("文章不存在"))
    }

    @Test func 批量分类只有全部成功才返回完全成功() {
        let 结果 = NativeBulkResult(
            requestedCount: 3,
            succeededCount: 3,
            skippedCount: 0,
            failedCount: 0,
            issues: []
        )

        let 结果状态 = BulkCategoryOutcomeMapper.outcome(
            result: 结果,
            error: nil,
            operation: .manual
        )

        #expect(结果状态 == .success(succeededCount: 3, skippedCount: 0))
    }

    @Test func 批量分类包含跳过时返回部分成功并格式化三组计数() throws {
        let 结果 = NativeBulkResult(
            requestedCount: 3,
            succeededCount: 1,
            skippedCount: 2,
            failedCount: 0,
            issues: [
                ArticleBulkIssue(articleID: 8, code: "NOT_ARCHIVED", message: "文章尚未归档"),
            ]
        )

        let 结果状态 = BulkCategoryOutcomeMapper.outcome(
            result: 结果,
            error: nil,
            operation: .manual
        )
        let 部分成功: (
            succeededCount: Int,
            skippedCount: Int,
            failedCount: Int,
            message: String
        )? = {
            guard case let .partial(succeededCount, skippedCount, failedCount, message) = 结果状态 else {
                return nil
            }
            return (succeededCount, skippedCount, failedCount, message)
        }()
        let 值 = try #require(部分成功)

        #expect(值.succeededCount == 1)
        #expect(值.skippedCount == 2)
        #expect(值.failedCount == 0)
        #expect(值.message.contains("成功 1 篇"))
        #expect(值.message.contains("跳过 2 篇"))
        #expect(值.message.contains("失败 0 篇"))
        #expect(值.message.contains("文章尚未归档"))
    }

    @Test func 批量分类没有成功项时返回失败并保留完整计数() throws {
        let 结果 = NativeBulkResult(
            requestedCount: 2,
            succeededCount: 0,
            skippedCount: 1,
            failedCount: 1,
            issues: [
                ArticleBulkIssue(articleID: 7, code: "NOT_ARCHIVED", message: "文章尚未归档"),
                ArticleBulkIssue(articleID: 8, code: "NOT_FOUND", message: "文章不存在"),
            ]
        )

        let 结果状态 = BulkCategoryOutcomeMapper.outcome(
            result: 结果,
            error: nil,
            operation: .manual
        )
        let 失败消息: String? = {
            guard case let .failure(message) = 结果状态 else { return nil }
            return message
        }()
        let 消息 = try #require(失败消息)

        #expect(消息.contains("成功 0 篇"))
        #expect(消息.contains("跳过 1 篇"))
        #expect(消息.contains("失败 1 篇"))
        #expect(消息.contains("文章尚未归档"))
        #expect(消息.contains("文章不存在"))
    }
}

private extension AppModel {
    static func fixture(
        user: AuthenticatedUser?,
        destination: AppDestination,
        selectedArticleID: Int?,
        libraryRepository: any LibraryLoading = 模拟资料库仓库(),
        libraryCache: any LibraryCaching = EmptyLibraryCache(),
        readerPositionStore: any ReaderPositionStoring = ReaderPositionStore()
    ) -> AppModel {
        let authModel = AuthModel(
            repository: AuthRepository(
                client: 无操作认证客户端(),
                store: 空会话存储()
            )
        )
        let model = AppModel(
            authModel: authModel,
            libraryModel: LibraryModel(
                repository: libraryRepository,
                cache: libraryCache,
                userID: user?.id,
                view: destination.libraryView ?? .inbox
            ),
            readerPositionStore: readerPositionStore
        )
        model.user = user
        model.destination = destination
        model.selectedArticleID = selectedArticleID
        return model
    }
}

private extension AppDestination {
    var libraryView: LibraryView? {
        switch self {
        case .inbox: .inbox
        case .favorites: .favorites
        case .archive: .archive
        case .published: .published
        default: nil
        }
    }
}

private actor 模拟资料库仓库: LibraryLoading {
    private var shouldHoldNextLoad = false
    private var heldContinuations: [Int: CheckedContinuation<ArticleListPage, Error>] = [:]
    private var requestedPageCount = 0

    func load(_ query: LibraryQuery) async throws -> ArticleListPage {
        let requestIndex = requestedPageCount
        requestedPageCount += 1
        if shouldHoldNextLoad {
            shouldHoldNextLoad = false
            return try await withCheckedThrowingContinuation { continuation in
                heldContinuations[requestIndex] = continuation
            }
        }
        return ArticleListPage(articles: [], total: 0, page: 1, perPage: 20, totalPages: 0)
    }

    func loadCounts(userID: Int?) async throws -> ArticleCounts {
        ArticleCounts(inbox: 0, favorites: 0, archive: 0, published: 0)
    }

    func loadSources(userID: Int?) async throws -> [LibrarySource] {
        []
    }

    func holdNextLoad() {
        shouldHoldNextLoad = true
    }

    func resumeHeldLoad(with result: Result<ArticleListPage, Error>) {
        let requestIndex = heldContinuations.keys.min() ?? -1
        guard let continuation = heldContinuations.removeValue(forKey: requestIndex) else {
            return
        }
        switch result {
        case .success(let page):
            continuation.resume(returning: page)
        case .failure(let error):
            continuation.resume(throwing: error)
        }
    }

    func waitForRequests(count: Int) async {
        while requestedPageCount < count {
            await Task.yield()
        }
    }

    func loadRequestCount() async -> Int {
        requestedPageCount
    }
}

private actor 内存资料库缓存: LibraryCaching {
    private var pages: [LibraryCacheScope: ArticleListPage] = [:]

    func load(scope: LibraryCacheScope) async throws -> ArticleListPage? {
        pages[scope]
    }

    func save(_ page: ArticleListPage, scope: LibraryCacheScope) async throws {
        pages[scope] = page
    }

    func clear(userID: Int?) async throws {
        pages = pages.filter { $0.key.userID != userID }
    }
}

private actor 可阻塞资料库缓存: LibraryCaching {
    private var clearContinuations: [CheckedContinuation<Void, Never>] = []
    private(set) var clearRequestCount = 0

    func load(scope: LibraryCacheScope) async throws -> ArticleListPage? {
        nil
    }

    func save(_ page: ArticleListPage, scope: LibraryCacheScope) async throws {}

    func clear(userID: Int?) async throws {
        clearRequestCount += 1
        await withCheckedContinuation { continuation in
            clearContinuations.append(continuation)
        }
    }

    func waitForClearRequest() async {
        while clearRequestCount == 0 {
            await Task.yield()
        }
    }

    func finishClear() {
        let continuations = clearContinuations
        clearContinuations = []
        continuations.forEach { $0.resume() }
    }
}

private extension AuthenticatedUser {
    static func fixture(id: Int, role: String = "admin") -> Self {
        AuthenticatedUser(id: id, username: role == "admin" ? "admin" : "reader", role: role, status: "active")
    }
}

private extension SessionTokens {
    static func fixture(refresh: String = String(repeating: "r", count: 48)) -> Self {
        SessionTokens(accessToken: "", refreshToken: refresh)
    }
}

private extension AuthDevice {
    static func fixture() -> Self {
        AuthDevice(id: "device-1", name: "测试 Mac", appVersion: "1.0.0")
    }
}

private struct 空会话存储: SessionStore {
    private let tokens: SessionTokens?

    init(tokens: SessionTokens? = nil) {
        self.tokens = tokens
    }

    func read() async throws -> SessionTokens? { tokens }
    func save(_ tokens: SessionTokens) async throws {}
    func clear() async throws {}
}

private struct 无操作认证客户端: AuthClient, Sendable {
    private let loginUser: AuthenticatedUser?

    init(loginUser: AuthenticatedUser? = nil) {
        self.loginUser = loginUser
    }

    func login(
        username: String,
        password: String,
        device: AuthDevice
    ) async throws -> AuthSessionResponse {
        guard let loginUser else {
            throw AppError.server
        }
        return AuthSessionResponse(
            accessToken: "access",
            refreshToken: String(repeating: "r", count: 48),
            user: loginUser,
            session: AuthSession(id: UUID().uuidString, expiresAt: nil)
        )
    }

    func refresh(
        refreshToken: String,
        device: AuthDevice?
    ) async throws -> AuthSessionResponse {
        throw AppError.server
    }
}

private struct 固定错误认证客户端: AuthClient, Sendable {
    let error: AppError

    func login(username: String, password: String, device: AuthDevice) async throws -> AuthSessionResponse {
        throw error
    }

    func refresh(refreshToken: String, device: AuthDevice?) async throws -> AuthSessionResponse {
        throw error
    }

    func logout(refreshToken: String) async throws {}

    func session(accessToken: String) async throws -> AuthenticatedUser {
        throw error
    }
}
