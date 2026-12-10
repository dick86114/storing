import Foundation
import Observation
import os
import QiankunjieCore
import QiankunjieNetworking

public protocol ReaderNetworkClient: Sendable {
    func articleDetail(
        _ selection: ReaderSelection
    ) async throws -> ArticleDetail
    func toggleFavorite(articleID: Int) async throws -> ReaderFavoriteResult
    func archive(articleID: Int, categoryID: Int?) async throws -> ReaderArchiveResult
    func unarchive(articleID: Int) async throws -> ReaderArchiveResult
    func publish(articleID: Int) async throws -> ReaderPublicationResult
    func unpublish(articleID: Int) async throws -> ReaderPublicationResult
    func refetch(articleID: Int) async throws -> ReaderRefetchResult
    func regenerateAI(articleID: Int) async throws -> ReaderAIResult
    func submitDeepAnalysis(articleID: Int) async throws -> DeepAnalysisResponse
    func deepAnalysis(articleID: Int) async throws -> DeepAnalysisResponse
    func deleteDeepAnalysis(articleID: Int) async throws -> DeepAnalysisResponse
    func classifyArticle(articleID: Int) async throws -> ReaderAIResult
    func delete(articleID: Int) async throws -> ReaderDeleteResult
    func permanentDelete(articleID: Int) async throws
    func renameArticle(articleID: Int, title: String) async throws
    func moveArticleToCategory(articleID: Int, categoryID: Int) async throws
}

/// 列表选择同时保留内部 ID 和公开令牌，避免游客公开阅读丢失路由。
public struct ReaderSelection: Hashable, Sendable {
    public let articleID: Int
    public let publicID: String?
    public let isGuest: Bool
    /// 列表中的创建时间用于识别文章 ID 被复用的情况，
    /// 避免命中另一篇文章遗留的正文缓存。
    public let expectedCreatedAt: Date?

    public init(
        articleID: Int,
        publicID: String?,
        isGuest: Bool,
        expectedCreatedAt: Date? = nil
    ) {
        let normalizedPublicID = publicID?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        self.articleID = articleID
        self.publicID = normalizedPublicID?.isEmpty == false ? normalizedPublicID : nil
        self.isGuest = isGuest
        self.expectedCreatedAt = expectedCreatedAt
    }
}

private struct ReaderPublicArticleEnvelope: Decodable {
    let article: ArticleDetail
}

public struct ReaderActionAvailability: Equatable, Sendable {
    public let allowsAccountActions: Bool
    public let originalURL: URL?
}

public enum ReaderActionPolicy {
    public static func availability(
        articleID: Int?,
        isGuest: Bool,
        isPerformingAction: Bool,
        originalURLText: String?
    ) -> ReaderActionAvailability {
        let allowsAccountActions = articleID != nil
            && !isGuest
            && !isPerformingAction
        let originalURL = safeOriginalURL(
            from: originalURLText,
            isPerformingAction: isPerformingAction
        )

        return ReaderActionAvailability(
            allowsAccountActions: allowsAccountActions,
            originalURL: originalURL
        )
    }

    private static func safeOriginalURL(
        from text: String?,
        isPerformingAction: Bool
    ) -> URL? {
        guard
            !isPerformingAction,
            let text,
            let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
            ReaderNavigationPolicy.decision(for: url) == .openExternally
        else {
            return nil
        }

        return url
    }
}

public struct ReaderFavoriteResult: Decodable, Sendable {
    public let isFavorited: Bool

    public init(isFavorited: Bool) {
        self.isFavorited = isFavorited
    }
}

public struct ReaderArchiveResult: Decodable, Sendable {
    public let isArchived: Bool
    public let category: ArticleCategory?

    public init(isArchived: Bool, category: ArticleCategory? = nil) {
        self.isArchived = isArchived
        self.category = category
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        isArchived = try container.decode(Bool.self, forKey: .isArchived)
        category = try container.decodeIfPresent(ArticleCategory.self, forKey: .category)
    }

    enum CodingKeys: String, CodingKey {
        case isArchived
        case category
    }
}

public struct ReaderPublicationResult: Decodable, Sendable {
    public let article: ArticleDetail?
    public let publicURL: String?

    public init(article: ArticleDetail?, publicURL: String?) {
        self.article = article
        self.publicURL = publicURL
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        article = try container.decodeIfPresent(ArticleDetail.self, forKey: .article)
        publicURL = try container.decodeIfPresent(String.self, forKey: .publicURL)
    }

    enum CodingKeys: String, CodingKey {
        case article
        case publicURL = "publicUrl"
    }
}

public struct ReaderRefetchResult: Decodable, Sendable {
    public let hasHTML: Bool

    public init(hasHTML: Bool) {
        self.hasHTML = hasHTML
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        hasHTML = try container.decode(Bool.self, forKey: .hasHTML)
    }

    enum CodingKeys: String, CodingKey {
        case hasHTML = "contentHtml"
    }
}

public struct ReaderAIResult: Decodable, Sendable {
    public let ok: Bool

    public init(ok: Bool) {
        self.ok = ok
    }
}

private struct ArchiveRequest: Encodable, Sendable {
    let categoryID: Int?

    enum CodingKeys: String, CodingKey {
        case categoryID = "categoryId"
    }
}

private struct ClassifyRequest: Encodable, Sendable {
    let overrideUserCategory = true
}

public struct ReaderDeleteResult: Decodable, Sendable {
    public let deleted: Bool

    public init(deleted: Bool) {
        self.deleted = deleted
    }
}

public protocol ReaderPositionStoring: Sendable {
    func readingState(articleID: Int) -> Data?
    func save(_ state: Data, articleID: Int)
    func remove(articleID: Int)
    func prepareUser(userID: Int?)
}

/// UserDefaults 自身线程安全；这里只保存文章独立的阅读状态。
public final class ReaderPositionStore: ReaderPositionStoring, @unchecked Sendable {
    private struct State {
        var userID: Int?
    }

    private let defaults: UserDefaults
    private let state: OSAllocatedUnfairLock<State>

    public init(defaults: UserDefaults = .standard, userID: Int? = nil) {
        self.defaults = defaults
        self.state = OSAllocatedUnfairLock(initialState: State(userID: userID))
        removeLegacyKeys(in: defaults)
    }

    public func readingState(articleID: Int) -> Data? {
        defaults.data(forKey: Self.key(articleID, userID: currentUserID))
    }

    public func save(_ state: Data, articleID: Int) {
        defaults.set(state, forKey: Self.key(articleID, userID: currentUserID))
    }

    public func remove(articleID: Int) {
        defaults.removeObject(forKey: Self.key(articleID, userID: currentUserID))
    }

    public func prepareUser(userID: Int?) {
        let transition = state.withLock { locked -> (changed: Bool, previous: Int?) in
            guard locked.userID != userID else { return (false, nil) }
            let previous = locked.userID
            locked.userID = userID
            return (true, previous)
        }
        guard transition.changed else { return }
        clear(userID: transition.previous)
    }

    private var currentUserID: Int? {
        state.withLock { $0.userID }
    }

    private func clear(userID: Int?) {
        let prefix = Self.scopePrefix(userID: userID)
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix(prefix) {
            defaults.removeObject(forKey: key)
        }
    }

    private func removeLegacyKeys(in defaults: UserDefaults) {
        let prefix = "qiankunjie.reader.readingPosition."
        for key in defaults.dictionaryRepresentation().keys
        where Self.isLegacyReadingPositionKey(key, prefix: prefix) {
            defaults.removeObject(forKey: key)
        }
    }

    private static func isLegacyReadingPositionKey(_ key: String, prefix: String) -> Bool {
        guard key.hasPrefix(prefix) else { return false }

        let articleID = key.dropFirst(prefix.count)
        return !articleID.isEmpty && articleID.allSatisfy { ("0"..."9").contains($0) }
    }

    private static func scopePrefix(userID: Int?) -> String {
        "qiankunjie.reader.readingPosition.user.\(userID ?? -1)."
    }

    private static func key(_ articleID: Int, userID: Int?) -> String {
        "\(scopePrefix(userID: userID))article.\(articleID)"
    }
}

public struct ReaderArticle: Sendable {
    public let detail: ArticleDetail
    public var isFavorited: Bool
    public var isArchived: Bool
    public var isPublished: Bool
    public var category: ArticleCategory?

    public init(detail: ArticleDetail) {
        self.detail = detail
        isFavorited = detail.isFavorited
        isArchived = detail.isArchived
        isPublished = detail.isPublished
        category = detail.category
    }

    public var id: Int { detail.id }
    public var title: String? { detail.title }
    public var decodedTitle: String? { detail.decodedTitle }
    public var author: String? { detail.author }
    public var source: String? { detail.source }
    public var originalURL: String? { detail.originalURL }
    public var coverImage: String? { detail.coverImage }
    public var publishTime: Date? { detail.publishTime }
    public var createdAt: Date? { detail.createdAt }
    public var aiSummary: String? { detail.aiSummary }
    public var aiCategory: String? { detail.aiCategory }
    public var aiTags: [String] { detail.aiTags }
    public var categoryResult: ArticleCategoryResult? { detail.categoryResult }
    public var contentHTML: String? { detail.contentHTML }
    public var contentMarkdown: String? { detail.contentMarkdown }
}

public struct DeepAnalysisReportRecord: Codable, Hashable, Sendable {
    public var version: Int?
    public var reportJson: DeepAnalysisReport?
    public var reportMarkdown: String?
    public var providerSnapshot: String?
    public var modelSnapshot: String?
    public var promptTokens: Int?
    public var completionTokens: Int?
    public var totalTokens: Int?
    public var contentTruncated: Bool?
    public var attempts: Int?
    public var durationMs: Int?
    public var generatedAt: Date?

    public init(
        version: Int? = nil,
        reportJson: DeepAnalysisReport? = nil,
        reportMarkdown: String? = nil,
        providerSnapshot: String? = nil,
        modelSnapshot: String? = nil,
        promptTokens: Int? = nil,
        completionTokens: Int? = nil,
        totalTokens: Int? = nil,
        contentTruncated: Bool? = nil,
        attempts: Int? = nil,
        durationMs: Int? = nil,
        generatedAt: Date? = nil
    ) {
        self.version = version
        self.reportJson = reportJson
        self.reportMarkdown = reportMarkdown
        self.providerSnapshot = providerSnapshot
        self.modelSnapshot = modelSnapshot
        self.promptTokens = promptTokens
        self.completionTokens = completionTokens
        self.totalTokens = totalTokens
        self.contentTruncated = contentTruncated
        self.attempts = attempts
        self.durationMs = durationMs
        self.generatedAt = generatedAt
    }
}

public struct DeepAnalysisResponse: Codable, Hashable, Sendable {
    public let reportRecord: DeepAnalysisReportRecord?
    public let summary: DeepAnalysisSummary?

    public var report: DeepAnalysisReport? {
        reportRecord?.reportJson
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let record = try? container.decode(DeepAnalysisReportRecord.self, forKey: .report),
           record.reportJson != nil
            || record.version != nil
            || record.reportMarkdown != nil
            || record.modelSnapshot != nil
            || record.generatedAt != nil {
            reportRecord = record
        } else if let legacyReport = try? container.decode(DeepAnalysisReport.self, forKey: .report) {
            reportRecord = DeepAnalysisReportRecord(reportJson: legacyReport)
        } else {
            reportRecord = nil
        }
        summary = try container.decodeIfPresent(DeepAnalysisSummary.self, forKey: .summary)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(reportRecord, forKey: .report)
        try container.encodeIfPresent(summary, forKey: .summary)
    }

    private enum CodingKeys: String, CodingKey {
        case report
        case summary
    }

    public init(report: DeepAnalysisReport?, summary: DeepAnalysisSummary?) {
        self.reportRecord = report.map { DeepAnalysisReportRecord(reportJson: $0) }
        self.summary = summary
    }

    public init(reportRecord: DeepAnalysisReportRecord?, summary: DeepAnalysisSummary?) {
        self.reportRecord = reportRecord
        self.summary = summary
    }
}

extension ReaderArticle {
    /// 动作会更新收藏、归档、分类等可变状态，缓存时合并为最新详情。
    func detailForCache(title: String?) -> ArticleDetail {
        ArticleDetail(
            id: detail.id,
            title: title ?? detail.title,
            author: detail.author,
            source: detail.source,
            originalURL: detail.originalURL,
            publicID: detail.publicID,
            coverImage: detail.coverImage,
            publishTime: detail.publishTime,
            createdAt: detail.createdAt,
            aiSummary: detail.aiSummary,
            aiCategory: detail.aiCategory,
            aiTags: detail.aiTags,
            category: category,
            categoryResult: detail.categoryResult,
            isFavorited: isFavorited,
            isArchived: isArchived,
            isPublished: isPublished,
            contentHTML: detail.contentHTML,
            contentMarkdown: detail.contentMarkdown,
            aiStatus: detail.aiStatus,
            aiErrorCode: detail.aiErrorCode,
            aiErrorMessage: detail.aiErrorMessage,
            aiModel: detail.aiModel,
            aiTotalTokens: detail.aiTotalTokens,
            updatedAt: detail.updatedAt
        )
    }
}

@MainActor
@Observable
public final class ReaderModel {
    public private(set) var article: ReaderArticle?
    /// 正文 HTML 在文章变化时一次性拼好；滚动与无关状态更新不再重复处理数 MB 字符串。
    public private(set) var displayHTML: String = ReaderHTMLDocument.empty
    public private(set) var articleID: Int?
    /// 用户手动修改后的标题，优先于服务端详情标题展示。
    public private(set) var titleOverride: String?
    public private(set) var selection: ReaderSelection?
    public private(set) var isLoading = false
    public private(set) var isPerformingAction = false
    public private(set) var isDeleted = false
    public private(set) var errorMessage: String?
    public private(set) var actionErrorMessage: String?
    /// 保留结构化错误类别，供分类选择器区分文章失效与普通失败。
    public private(set) var actionError: AppError?
    public private(set) var contentToken = ""
    @ObservationIgnored public private(set) var savedReadingState: Data?
    public private(set) var deepAnalysis: DeepAnalysisResponse?
    public var onDeleted: (() -> Void)?
    @ObservationIgnored public var onCategoryAffectingChange: (() -> Void)?

    private let client: any ReaderNetworkClient
    private let positionStore: any ReaderPositionStoring
    private let articleCache: any ReaderArticleCaching
    public private(set) var userID: Int?
    private var requestGeneration = 0
    private var actionGeneration = 0
    private var aiPollTask: Task<Void, Never>?
    private var deepAnalysisPollTask: Task<Void, Never>?
    private var aiPollToken = 0
    private var deepAnalysisPollToken = 0

    public init(
        client: any ReaderNetworkClient = APIClient(),
        positionStore: any ReaderPositionStoring = ReaderPositionStore(),
        articleCache: any ReaderArticleCaching = EmptyReaderArticleCache(),
        userID: Int? = nil
    ) {
        self.client = client
        self.positionStore = positionStore
        self.articleCache = articleCache
        self.userID = userID
        positionStore.prepareUser(userID: userID)
    }

    public func prepareUser(userID: Int?) {
        guard self.userID != userID else { return }
        positionStore.prepareUser(userID: userID)
        actionGeneration += 1
        self.userID = userID
        article = nil
        displayHTML = ReaderHTMLDocument.empty
        articleID = nil
        selection = nil
        savedReadingState = nil
        deepAnalysis = nil
        deepAnalysisPollToken += 1
        deepAnalysisPollTask?.cancel()
        deepAnalysisPollTask = nil
        isPerformingAction = false
        actionError = nil
        actionErrorMessage = nil
        stopAIPolling()
    }

    private func composeDisplayHTML() -> String {
        guard let article else {
            return ReaderHTMLDocument.empty
        }

        if let html = article.contentHTML?.trimmingCharacters(in: .whitespacesAndNewlines),
           !html.isEmpty {
            return ReaderHTMLDocument.insertingCover(article.coverImage, into: html)
        }

        return ReaderHTMLDocument.insertingCover(
            article.coverImage,
            into: ReaderHTMLDocument.fallback(for: article.detail)
        )
    }

    public func open(
        _ selection: ReaderSelection,
        loadingDeepAnalysisConcurrently: Bool = false
    ) async {
        actionGeneration += 1
        requestGeneration += 1
        stopAIPolling()
        deepAnalysis = nil
        deepAnalysisPollToken += 1
        deepAnalysisPollTask?.cancel()
        deepAnalysisPollTask = nil
        // 正文详情与深度解析互不依赖，可并发请求；切文时由 articleID 校验丢弃旧响应。
        var concurrentDeepTask: Task<Void, Never>?
        if loadingDeepAnalysisConcurrently, !selection.isGuest {
            concurrentDeepTask = Task { [weak self] in
                await self?.loadDeepAnalysis(selection: selection)
            }
        }
        await load(selection, requestGeneration: requestGeneration)
        await concurrentDeepTask?.value
    }

    public func open(articleID: Int) async {
        await open(
            ReaderSelection(
                articleID: articleID,
                publicID: nil,
                isGuest: false
            )
        )
    }

    private func load(
        _ selection: ReaderSelection,
        requestGeneration generation: Int,
        ignoresCache: Bool = false
    ) async {
        self.articleID = selection.articleID
        self.selection = selection
        titleOverride = nil
        isDeleted = false
        errorMessage = nil
        actionErrorMessage = nil
        actionError = nil
        savedReadingState = positionStore.readingState(
            articleID: selection.articleID
        )

        if !ignoresCache {
            let cached = try? await articleCache.load(
                selection: selection,
                userID: userID
            )
            if
                let cached,
                requestGeneration == generation,
                cached.id == selection.articleID
            {
                article = ReaderArticle(detail: cached)
                displayHTML = composeDisplayHTML()
                contentToken = UUID().uuidString
                errorMessage = nil
                isLoading = false
                scheduleDeepAnalysisPollingIfPending()
                scheduleAIPollingIfPending()
                return
            }
        }

        isLoading = true

        do {
            let detail = try await client.articleDetail(selection)
            guard requestGeneration == generation else {
                return
            }

            article = ReaderArticle(detail: detail)
            displayHTML = composeDisplayHTML()
            contentToken = UUID().uuidString
            errorMessage = nil
            scheduleDeepAnalysisPollingIfPending()
            scheduleAIPollingIfPending()
            isLoading = false
            try? await articleCache.save(
                detail,
                selection: selection,
                userID: userID
            )
        } catch {
            guard requestGeneration == generation else {
                return
            }
            errorMessage = Self.message(for: error)
        }

        if requestGeneration == generation {
            isLoading = false
        }
    }

    public func updateReadingState(
        _ state: Data,
        contentToken: String? = nil
    ) {
        guard let articleID else {
            return
        }
        guard contentToken == nil || contentToken == self.contentToken else {
            return
        }

        savedReadingState = state
        positionStore.save(state, articleID: articleID)
    }

    public func toggleFavorite() async {
        await performAction { articleID, actionGeneration in
            let result = try await self.client.toggleFavorite(articleID: articleID)
            guard self.isCurrentAction(actionGeneration) else {
                return
            }
            self.article?.isFavorited = result.isFavorited
        }
    }

    @discardableResult
    public func archive(categoryID: Int? = nil) async -> Bool {
        await performAction { articleID, actionGeneration in
            let result = try await self.client.archive(
                articleID: articleID,
                categoryID: categoryID
            )
            guard self.isCurrentAction(actionGeneration) else {
                return
            }
            self.article?.isArchived = result.isArchived
            if let category = result.category {
                self.article?.category = category
            }
            self.startAIPolling()
            self.onCategoryAffectingChange?()
        }
    }

    public func moveToInbox() async {
        await performAction { articleID, actionGeneration in
            let result = try await self.client.unarchive(articleID: articleID)
            guard self.isCurrentAction(actionGeneration) else {
                return
            }
            self.article?.isArchived = result.isArchived
            self.onCategoryAffectingChange?()
        }
    }

    public func publish() async {
        await performAction { articleID, actionGeneration in
            let result = try await self.client.publish(articleID: articleID)
            guard self.isCurrentAction(actionGeneration) else {
                return
            }
            self.applyPublication(result, published: true)
        }
    }

    public func unpublish() async {
        await performAction { articleID, actionGeneration in
            let result = try await self.client.unpublish(articleID: articleID)
            guard self.isCurrentAction(actionGeneration) else {
                return
            }
            self.applyPublication(result, published: false)
        }
    }

    public func refetch() async {
        await performAction { articleID, _ in
            _ = try await self.client.refetch(articleID: articleID)
            await self.reloadCurrentArticle()
        }
    }

    public func regenerateAI() async {
        await performAction { articleID, _ in
            _ = try await self.client.regenerateAI(articleID: articleID)
            await self.reloadCurrentArticle()
            self.startAIPolling()
        }
    }

    @discardableResult
    public func submitDeepAnalysis() async -> Bool {
        guard let selection else { return false }
        let targetArticleID = selection.articleID
        let generation = requestGeneration
        deepAnalysis = DeepAnalysisResponse(report: nil, summary: DeepAnalysisSummary(status: "queued"))
        do {
            let response = try await client.submitDeepAnalysis(articleID: selection.articleID)
            // 切文后旧请求的响应不能落到新文章上。
            guard articleID == targetArticleID, requestGeneration == generation else {
                return false
            }
            if response.summary == nil {
                deepAnalysis = DeepAnalysisResponse(
                    report: nil,
                    summary: DeepAnalysisSummary(status: "queued")
                )
            } else {
                deepAnalysis = response
            }
        } catch {
            guard articleID == targetArticleID, requestGeneration == generation else {
                return false
            }
            deepAnalysis = DeepAnalysisResponse(
                report: nil,
                summary: DeepAnalysisSummary(
                    status: "failed",
                    errorCode: Self.deepAnalysisErrorCode(for: error),
                    errorMessage: Self.message(for: error)
                )
            )
            actionErrorMessage = Self.message(for: error)
            return false
        }
        await loadDeepAnalysis(selection: selection)
        guard articleID == targetArticleID, requestGeneration == generation else {
            return false
        }
        scheduleDeepAnalysisPollingIfPending()
        return true
    }

    public func loadDeepAnalysisForCurrentArticle() async {
        guard let selection else { return }
        await loadDeepAnalysis(selection: selection)
    }

    @discardableResult
    public func deleteDeepAnalysis() async -> Bool {
        guard let selection else { return false }
        let targetArticleID = selection.articleID
        let generation = requestGeneration
        do {
            deepAnalysisPollTask?.cancel()
            let response = try await client.deleteDeepAnalysis(articleID: selection.articleID)
            guard articleID == targetArticleID, requestGeneration == generation else {
                return false
            }
            deepAnalysis = response
            return true
        } catch {
            guard articleID == targetArticleID, requestGeneration == generation else {
                return false
            }
            actionErrorMessage = Self.message(for: error)
            return false
        }
    }

    private func loadDeepAnalysis(selection: ReaderSelection) async {
        guard articleID == selection.articleID else { return }
        do {
            let response = try await client.deepAnalysis(articleID: selection.articleID)
            guard articleID == selection.articleID, self.selection?.articleID == selection.articleID else {
                return
            }
            deepAnalysis = response
        } catch {
            guard articleID == selection.articleID else { return }
            if deepAnalysis == nil {
                deepAnalysis = DeepAnalysisResponse(
                    report: nil,
                    summary: DeepAnalysisSummary(status: "not_generated")
                )
            }
        }
        guard articleID == selection.articleID else { return }
        scheduleDeepAnalysisPollingIfPending()
    }

    @discardableResult
    public func classifyArticle() async -> Bool {
        await performAction { articleID, actionGeneration in
            _ = try await self.client.classifyArticle(articleID: articleID)
            await self.reloadCurrentArticle()
            guard self.isCurrentAction(actionGeneration) else { return }
            self.startAIPolling()
            self.onCategoryAffectingChange?()
        }
    }

    public func delete() async {
        await performAction { articleID, actionGeneration in
            do {
                let result = try await self.client.delete(articleID: articleID)
                guard result.deleted, isCurrentAction(actionGeneration) else { return }
            } catch AppError.contentUnavailable {
                // 文章已不存在时按删除完成收尾，避免阅读器停留在一篇已删文章上。
            }
            if isCurrentAction(actionGeneration) {
                self.isDeleted = true
                self.positionStore.remove(articleID: articleID)
                await self.removeCachedArticle()
                self.onDeleted?()
                self.onCategoryAffectingChange?()
            }
        }
    }

    public func deletePermanent() async {
        await performAction { articleID, actionGeneration in
            do {
                try await self.client.permanentDelete(articleID: articleID)
            } catch AppError.contentUnavailable {
                // 首次请求可能已删除成功但响应丢失；404 视为已彻底删除。
            }
            if isCurrentAction(actionGeneration) {
                self.isDeleted = true
                self.positionStore.remove(articleID: articleID)
                await self.removeCachedArticle()
                self.onDeleted?()
                self.onCategoryAffectingChange?()
            }
        }
    }

    public func moveToCategory(_ categoryID: Int) async -> Bool {
        await performAction { articleID, actionGeneration in
            try await self.client.moveArticleToCategory(articleID: articleID, categoryID: categoryID)
            guard self.isCurrentAction(actionGeneration) else { return }
            await self.reloadCurrentArticle()
            self.onCategoryAffectingChange?()
        }
    }

    /// 归档后的 AI 任务是后台完成的；阅读器需要定时回读，不能永远停留“生成中”。
    private func scheduleAIPollingIfPending() {
        guard let article, article.detail.aiStatus == "queued" || article.detail.aiStatus == "running" else {
            stopAIPolling()
            return
        }
        startAIPolling()
    }

    private func scheduleDeepAnalysisPollingIfPending() {
        guard
            let selection,
            let status = deepAnalysis?.summary?.status,
            status == "queued" || status == "running",
            deepAnalysisPollTask == nil
        else {
            return
        }
        deepAnalysisPollToken += 1
        let token = deepAnalysisPollToken
        let pollingSelection = selection
        deepAnalysisPollTask = Task { [weak self] in
            defer {
                Task { @MainActor [weak self] in
                    guard let self, self.deepAnalysisPollToken == token else { return }
                    self.deepAnalysisPollTask = nil
                }
            }
            let startedAt = ContinuousClock.now
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(4))
                guard let self, !Task.isCancelled else { return }
                // 总时长封顶，避免服务端任务卡死时无限轮询。
                if startedAt.duration(to: .now) > .seconds(180) { break }
                await self.loadDeepAnalysis(selection: pollingSelection)
                let status = self.deepAnalysis?.summary?.status
                if status != "queued" && status != "running" {
                    break
                }
            }
        }
    }

    private func startAIPolling() {
        guard aiPollTask == nil else { return }
        aiPollToken += 1
        let token = aiPollToken
        aiPollTask = Task { [weak self] in
            defer {
                Task { @MainActor [weak self] in
                    guard let self, self.aiPollToken == token else { return }
                    self.aiPollTask = nil
                }
            }
            let startedAt = ContinuousClock.now
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                guard let self, await self.refreshAIStatusOnce() else { break }
                if startedAt.duration(to: .now) > .seconds(90) { break }
            }
        }
    }

    private func stopAIPolling() {
        aiPollToken += 1
        aiPollTask?.cancel()
        aiPollTask = nil
    }

    @discardableResult
    public func refreshAIStatusOnce() async -> Bool {
        guard let selection, let currentArticle = article else { return false }
        let previousStatus = currentArticle.detail.aiStatus
        let previousCategoryID = currentArticle.category?.id

        do {
            let detail = try await client.articleDetail(selection)
            guard articleID == selection.articleID, article?.id == currentArticle.id else { return false }
            article = ReaderArticle(detail: detail)
            displayHTML = composeDisplayHTML()
            errorMessage = nil
            try? await articleCache.save(
                detail,
                selection: selection,
                userID: userID
            )
            let status = detail.aiStatus
            let wasPending = previousStatus == "queued" || previousStatus == "running"
            let isPending = status == "queued" || status == "running"
            if (wasPending && !isPending) || previousCategoryID != article?.category?.id {
                onCategoryAffectingChange?()
            }
            return status == "queued" || status == "running"
        } catch {
            // 轮询失败不打断阅读，下一轮或手动刷新再尝试。
            return true
        }
    }

    private func applyPublication(
        _ result: ReaderPublicationResult,
        published: Bool
    ) {
        article?.isPublished = result.article?.isPublished ?? published
    }

    @discardableResult
    private func performAction(
        _ action: (Int, Int) async throws -> Void
    ) async -> Bool {
        guard let selection, !isPerformingAction else {
            return false
        }

        let articleID = selection.articleID
        actionGeneration += 1
        let generation = actionGeneration
        isPerformingAction = true
        actionErrorMessage = nil
        actionError = nil
        defer {
            if isCurrentAction(generation) {
                isPerformingAction = false
            }
        }

        do {
            try await action(articleID, generation)
            guard isCurrentAction(generation) else {
                return false
            }
            await saveCurrentArticleToCache()
            return true
        } catch {
            guard isCurrentAction(generation) else {
                return false
            }
            actionError = error as? AppError
            actionErrorMessage = Self.message(for: error)
            return false
        }
    }

    private func reloadCurrentArticle() async {
        guard let selection else {
            return
        }

        requestGeneration += 1
        await load(
            selection,
            requestGeneration: requestGeneration,
            ignoresCache: true
        )
    }

    private func saveCurrentArticleToCache() async {
        guard let article, let selection, !isDeleted else {
            return
        }
        let detail = article.detailForCache(title: titleOverride)
        try? await articleCache.save(
            detail,
            selection: selection,
            userID: userID
        )
    }

    private func removeCachedArticle() async {
        guard let selection else {
            return
        }
        try? await articleCache.remove(
            selection: selection,
            userID: userID
        )
    }

    private func isCurrentAction(_ generation: Int) -> Bool {
        actionGeneration == generation
    }

    private static func message(for error: any Error) -> String {
        guard let appError = error as? AppError else {
            return "文章操作失败，请稍后重试"
        }

        return switch appError {
        case .network:
            "网络连接失败，请稍后重试"
        case .authenticationRequired:
            "登录已失效，请重新登录"
        case .forbidden:
            "当前账号无权执行该操作"
        case .rateLimited:
            "操作过于频繁，请稍后再试"
        case .contentUnavailable:
            "请求的文章不可用"
        case let .categoryUnavailable(message):
            message
        case let .categoryConflict(message):
            message
        case .invalidInput:
            "文章请求无效，请刷新后重试"
        case let .serverMessage(message):
            message
        case .server:
            "服务暂时不可用，请稍后重试"
        }
    }

    private static func deepAnalysisErrorCode(for error: any Error) -> String? {
        error is AppError ? "AI_GENERATION_FAILED" : nil
    }
}

/// 服务端 HTML 缺失时保留元信息和可读文本，不伪造抓取结果。
enum ReaderHTMLDocument {
    static let empty = fallbackDocument(
        title: "未选择文章",
        source: nil,
        summary: nil,
        bodyText: nil,
        bodyMessage: "请从左侧列表选择一篇文章"
    )

    static func fallback(for article: ArticleDetail) -> String {
        let bodyText = article.contentMarkdown?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let summary = article.aiSummary ?? article.aiCategory
        let hasBody = bodyText?.isEmpty == false

        return fallbackDocument(
            title: article.title ?? "未命名文章",
            source: article.source,
            summary: summary,
            bodyText: hasBody ? bodyText : nil,
            bodyMessage: hasBody ? nil : "暂无正文，请重新抓取"
        )
    }

    static func insertingCover(
        _ coverImage: String?,
        into html: String
    ) -> String {
        guard
            let coverImage,
            !coverImage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            return html
        }

        let cover = """
        <figure class="storing-cover">
          <img src="\(escaped(coverImage))" alt="文章封面" loading="eager" decoding="async">
        </figure>
        """

        guard let bodyStart = html.range(
            of: "<body",
            options: [.caseInsensitive, .regularExpression]
        ) else {
            return cover + html
        }

        guard let bodyTagEnd = html[bodyStart.upperBound...].firstIndex(of: ">") else {
            return cover + html
        }

        let insertionIndex = html.index(after: bodyTagEnd)
        // 正文开头已经有同一张封面图时不再重复插入，避免出现两张相同图片。
        if
            let firstImage = firstImageSource(in: html, from: insertionIndex),
            normalizedImageSource(firstImage) == normalizedImageSource(coverImage)
        {
            return html
        }
        return html[..<insertionIndex] + "\n" + cover + html[insertionIndex...]
    }

    /// 取正文里第一张 `<img>` 的 src，用于封面去重。
    private static func firstImageSource(
        in html: String,
        from index: String.Index
    ) -> String? {
        guard
            index < html.endIndex,
            let imgRange = html.range(
                of: "<img",
                options: .caseInsensitive,
                range: index..<html.endIndex
            ),
            let tagEnd = html[imgRange.upperBound...].firstIndex(of: ">")
        else {
            return nil
        }

        let tag = html[imgRange.lowerBound...tagEnd]
        guard
            let srcRange = tag.range(of: "src=", options: .caseInsensitive)
        else {
            return nil
        }

        var rest = tag[srcRange.upperBound...]
        guard let quote = rest.first else { return nil }
        if quote == "\"" || quote == "'" {
            rest = rest.dropFirst()
            guard let end = rest.firstIndex(of: quote) else { return nil }
            return String(rest[..<end])
        }
        return String(rest.prefix { !$0.isWhitespace && $0 != ">" })
    }

    /// 标准化图片地址：补齐协议、去掉查询参数与片段，再忽略大小写比较。
    private static func normalizedImageSource(_ value: String) -> String {
        var trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("//") {
            trimmed = "https:" + trimmed
        }
        guard var components = URLComponents(string: trimmed) else {
            return trimmed.lowercased()
        }
        components.query = nil
        components.fragment = nil
        var normalized = components.string ?? trimmed
        if normalized.lowercased().hasPrefix("http://") {
            normalized = "https://" + normalized.dropFirst("http://".count)
        }
        return normalized.lowercased()
    }

    private static func fallbackDocument(
        title: String,
        source: String?,
        summary: String?,
        bodyText: String?,
        bodyMessage: String?
    ) -> String {
        let sections = [
            summarySection(summary),
            bodySection(bodyText, message: bodyMessage),
        ]
            .filter { !$0.isEmpty }
            .joined(separator: "\n")

        return """
        <!doctype html>
        <html lang="zh-CN">
        <head>
          <meta charset="utf-8">
          <meta name="viewport" content="width=device-width, initial-scale=1">
          <title>\(escaped(title))</title>
          <style>
            body { margin: 0; padding: 32px; font: 17px/1.75 -apple-system, sans-serif; color: #1d1d1f; background: #ffffff; }
            main { max-width: 720px; margin: 0 auto; }
            h1 { font-size: 28px; line-height: 1.25; margin: 0 0 8px; }
            p { margin: 0 0 18px; }
            .meta { color: #6e6e73; font-size: 14px; }
            .summary { padding: 16px; border-left: 3px solid #3478f6; background: #f5f5f7; }
          </style>
        </head>
        <body><main>
          <h1>\(escaped(title))</h1>
          <p class="meta">\(source.map { "来源：\(escaped($0))" } ?? "乾坤戒")</p>
          \(sections)
        </main></body></html>
        """
    }

    private static func summarySection(_ summary: String?) -> String {
        guard let text = summary?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty else {
            return ""
        }
        return "<section class=\"summary\">\(escaped(text))</section>"
    }

    private static func bodySection(_ text: String?, message: String?) -> String {
        if let text {
            let paragraphs = text.components(separatedBy: "\n\n")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .map { "<p>\(escaped($0).replacingOccurrences(of: "\\n", with: "<br />"))</p>" }
                .joined(separator: "\n")
            if !paragraphs.isEmpty {
                return "<article>\(paragraphs)</article>"
            }
        }

        guard let message else {
            return ""
        }
        return "<article><p>\(escaped(message))</p></article>"
    }

    private static func escaped(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}

extension APIClient: ReaderNetworkClient {
    private struct ReaderRenameEnvelope: Decodable {
        let articleId: Int
        let title: String
    }

private struct ReaderPermanentDeleteEnvelope: Decodable {
    let articleId: Int
    let deleted: Bool
}

private struct ReaderCategoryUpdateEnvelope: Decodable {
    let articleId: Int
    let updatedCount: Int
}

    public func permanentDelete(articleID: Int) async throws {
        let _: ReaderPermanentDeleteEnvelope = try await send(
            .delete("articles/\(articleID)/permanent"),
            authenticated: true
        )
    }

    public func renameArticle(articleID: Int, title: String) async throws {
        let body = try JSONEncoder().encode(["title": title])
        let _: ReaderRenameEnvelope = try await send(
            .patch("articles/\(articleID)/title", body: body),
            authenticated: true
        )
    }

    public func moveArticleToCategory(articleID: Int, categoryID: Int) async throws {
        let body = try JSONEncoder().encode(["categoryId": categoryID])
        let _: ReaderCategoryUpdateEnvelope = try await send(
            .patch("articles/\(articleID)/category", body: body),
            authenticated: true
        )
    }

    public func articleDetail(
        _ selection: ReaderSelection
    ) async throws -> ArticleDetail {
        if
            selection.isGuest,
            let publicID = selection.publicID
        {
            let encodedPublicID = publicID.addingPercentEncoding(
                withAllowedCharacters: .urlPathAllowed
            ) ?? publicID
            let publication: ReaderPublicArticleEnvelope = try await send(
                .get("publications/\(encodedPublicID)"),
                authenticated: false
            )
            return publication.article
        }

        return try await send(
            .get(
                "articles/\(selection.articleID)",
                queryItems: [
                    URLQueryItem(name: "format", value: "html"),
                    URLQueryItem(name: "htmlVariant", value: "desktop"),
                ]
            ),
            authenticated: true
        )
    }

    public func toggleFavorite(articleID: Int) async throws -> ReaderFavoriteResult {
        try await send(.post("articles/\(articleID)/favorite"), authenticated: true)
    }

    public func archive(articleID: Int, categoryID: Int?) async throws -> ReaderArchiveResult {
        try await send(
            .post(
                "articles/\(articleID)/archive",
                body: try JSONEncoder.qiankunjie.encode(ArchiveRequest(categoryID: categoryID))
            ),
            authenticated: true
        )
    }

    public func unarchive(articleID: Int) async throws -> ReaderArchiveResult {
        try await send(.post("articles/\(articleID)/unarchive"), authenticated: true)
    }

    public func publish(articleID: Int) async throws -> ReaderPublicationResult {
        try await send(.post("articles/\(articleID)/publish"), authenticated: true)
    }

    public func unpublish(articleID: Int) async throws -> ReaderPublicationResult {
        try await send(.post("articles/\(articleID)/unpublish"), authenticated: true)
    }

    public func refetch(articleID: Int) async throws -> ReaderRefetchResult {
        try await send(.post("articles/\(articleID)/refetch"), authenticated: true)
    }

    public func regenerateAI(articleID: Int) async throws -> ReaderAIResult {
        try await send(.post("articles/\(articleID)/regenerate-ai"), authenticated: true)
    }

    public func submitDeepAnalysis(articleID: Int) async throws -> DeepAnalysisResponse {
        try await send(.post(DeepAnalysisAPIPaths.submit(articleID: articleID)), authenticated: true)
    }

    public func deepAnalysis(articleID: Int) async throws -> DeepAnalysisResponse {
        try await send(.get(DeepAnalysisAPIPaths.submit(articleID: articleID)), authenticated: true)
    }

    public func deleteDeepAnalysis(articleID: Int) async throws -> DeepAnalysisResponse {
        try await send(.delete(DeepAnalysisAPIPaths.delete(articleID: articleID)), authenticated: true)
    }

    public func classifyArticle(articleID: Int) async throws -> ReaderAIResult {
        try await send(
            .post(
                "articles/\(articleID)/classify",
                body: try JSONEncoder.qiankunjie.encode(ClassifyRequest())
            ),
            authenticated: true
        )
    }

    public func delete(articleID: Int) async throws -> ReaderDeleteResult {
        try await send(.delete("articles/\(articleID)"), authenticated: true)
    }
}

extension ReaderModel {
    /// 修改文章标题：服务端保存成功后更新本地展示，并回读失败原因。
    public func rename(title: String) async {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let article, !trimmed.isEmpty, trimmed != (titleOverride ?? article.title ?? "") else { return }
        let targetArticleID = article.id
        let generation = requestGeneration
        do {
            try await client.renameArticle(articleID: targetArticleID, title: trimmed)
            guard articleID == targetArticleID, requestGeneration == generation else { return }
            titleOverride = trimmed
            errorMessage = nil
            await saveCurrentArticleToCache()
        } catch {
            guard articleID == targetArticleID, requestGeneration == generation else { return }
            errorMessage = Self.message(for: error)
        }
    }
}
