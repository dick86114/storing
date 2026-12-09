import AppKit
import Combine
import QiankunjieCore
import QiankunjieDesignSystem
import QiankunjieNetworking
import QiankunjieReader
import UniformTypeIdentifiers
import SwiftUI

/// 滚动进度单独放进可观察盒子，只让 2pt 进度条订阅；
/// 阅读正文、工具栏和 HTML 头部不再因每一帧滚动而重算。
@MainActor
@Observable
final class ReaderProgressState {
    var progress: Double = 0
    @ObservationIgnored var lastPersistedProgress: Double = -1
}

/// 顶部文档 HTML 的记忆缓存：同一组标题 / AI / 深度解析输入只组装一次，
/// 避免滚动或无关状态变化时反复跑正文正则计算阅读时长。
@MainActor
final class ReaderHeaderHTMLCache {
    private var key: String?
    private var html = ""

    func header(for key: String, build: () -> String) -> String {
        if self.key == key {
            return html
        }
        let value = build()
        self.key = key
        self.html = value
        return value
    }
}

private struct ReaderProgressTrackObserver: View {
    let state: ReaderProgressState

    var body: some View {
        ReadingProgressTrack(progress: state.progress)
    }
}

struct ReaderPaneView: View {
    let selection: ReaderSelection?
    let userID: Int?
    let categoryCatalog: CategoryCatalogModel
    let appFont: AppFontPreference
    let readerContentWidth: ReaderContentWidthPreference
    let onReaderContentWidthChange: (ReaderContentWidthPreference) -> Void
    let readerMeasure: ReaderMeasurePreference
    let positionStore: any ReaderPositionStoring
    let articleCache: any ReaderArticleCaching
    let webCache: ReaderWebCache
    let networkClient: any ReaderNetworkClient
    let readingActivity: ReadingActivityStore?
    let showReadingProgressBar: Bool
    let breadcrumbTitle: String
    let inboxCount: Int
    let isFocusMode: Bool
    let isCollectHistoryContext: Bool
    let showsTrafficLightClearance: Bool
    let onShowSidebar: (() -> Void)?
    let onToggleFocus: () -> Void
    let onOpenLastRead: (Int) -> Void
    let onCollect: () -> Void
    let onSearch: () -> Void
    let onCollectHistory: () -> Void
    let onOpenSettings: () -> Void
    let onClose: () -> Void
    let onLibraryDidChange: () -> Void

    @State private var model: ReaderModel
    @State private var pendingAction: ReaderArticleAction?
    @State private var selectedImageURL: URL?
    @State private var isRenaming = false
    @State private var isPurgeConfirming = false
    @State private var renameDraft = ""
    @State private var categorySheetMode: ReaderCategorySheetMode?
    @State private var isDeepAnalysisPresented = false
    @State private var isDeepAnalysisConfirming = false
    @State private var isDeleteDeepAnalysisConfirming = false
    @State private var isWebContentReady = false
    @State private var webReadyFallbackTask: Task<Void, Never>?
    @State private var readingProgress = ReaderProgressState()
    @State private var headerCache = ReaderHeaderHTMLCache()
    @State private var deepAnalysisObsidianDraft: ObsidianExportDraft?
    @State private var exportErrorMessage: String?
    @State private var articleExportAlert: ArticleExportAlert?
    @State private var articleExportObsidianDraft: ObsidianExportDraft?
    @State private var isExportingArticle = false
    @State private var categoryReasonAlert: CategoryReasonAlert?
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.qiankunjieThemeStyle) private var themeStyle
    @Environment(\.qiankunjiePalette) private var palette

    init(
        selection: ReaderSelection?,
        userID: Int?,
        categoryCatalog: CategoryCatalogModel,
        appFont: AppFontPreference = .standard,
        readerContentWidth: ReaderContentWidthPreference = .normal,
        onReaderContentWidthChange: @escaping (ReaderContentWidthPreference) -> Void = { _ in },
        readerMeasure: ReaderMeasurePreference = .comfortable,
        positionStore: any ReaderPositionStoring,
        articleCache: any ReaderArticleCaching = EmptyReaderArticleCache(),
        webCache: ReaderWebCache = ReaderWebCache(),
        networkClient: any ReaderNetworkClient = APIClient(),
        readingActivity: ReadingActivityStore? = nil,
        showReadingProgressBar: Bool = true,
        breadcrumbTitle: String = "收件箱",
        inboxCount: Int = 0,
        isFocusMode: Bool = false,
        isCollectHistoryContext: Bool = false,
        showsTrafficLightClearance: Bool = false,
        onShowSidebar: (() -> Void)? = nil,
        onToggleFocus: @escaping () -> Void = {},
        onOpenLastRead: @escaping (Int) -> Void = { _ in },
        onCollect: @escaping () -> Void = {},
        onSearch: @escaping () -> Void = {},
        onCollectHistory: @escaping () -> Void = {},
        onOpenSettings: @escaping () -> Void = {},
        onClose: @escaping () -> Void,
        onLibraryDidChange: @escaping () -> Void,
        onCategoryAffectingChange: @escaping () -> Void = {},
        showsDeepAnalysisConfirmationOnAppear: Bool = false,
        showsDeepAnalysisReportOnAppear: Bool = false
    ) {
        self.selection = selection
        self.userID = userID
        self.categoryCatalog = categoryCatalog
        self.appFont = appFont
        self.readerContentWidth = readerContentWidth
        self.onReaderContentWidthChange = onReaderContentWidthChange
        self.readerMeasure = readerMeasure
        self.positionStore = positionStore
        self.articleCache = articleCache
        self.webCache = webCache
        self.networkClient = networkClient
        self.readingActivity = readingActivity
        self.showReadingProgressBar = showReadingProgressBar
        self.breadcrumbTitle = breadcrumbTitle
        self.inboxCount = inboxCount
        self.isFocusMode = isFocusMode
        self.isCollectHistoryContext = isCollectHistoryContext
        self.showsTrafficLightClearance = showsTrafficLightClearance
        self.onShowSidebar = onShowSidebar
        self.onToggleFocus = onToggleFocus
        self.onOpenLastRead = onOpenLastRead
        self.onCollect = onCollect
        self.onSearch = onSearch
        self.onCollectHistory = onCollectHistory
        self.onOpenSettings = onOpenSettings
        self.onClose = onClose
        self.onLibraryDidChange = onLibraryDidChange
        let readerModel = ReaderModel(
            client: networkClient,
            positionStore: positionStore,
            articleCache: articleCache,
            userID: userID
        )
        readerModel.onCategoryAffectingChange = onCategoryAffectingChange
        _model = State(initialValue: readerModel)
        _isDeepAnalysisConfirming = State(initialValue: showsDeepAnalysisConfirmationOnAppear)
        _isDeepAnalysisPresented = State(initialValue: showsDeepAnalysisReportOnAppear)
    }

    var body: some View {
        Group {
            if let selection {
                if model.article?.id != selection.articleID,
                   let errorMessage = model.errorMessage {
                    errorView(errorMessage)
                } else if let article = model.article {
                    // 始终保留同一个阅读器视图槽位：切文时用鱼骨遮住上一篇，
                    // DOM/标题就绪后原位更新同一个 WKWebView，不销毁内容进程。
                    let isCurrentArticle = article.id == selection.articleID
                    reader(article)
                        .allowsHitTesting(isCurrentArticle)
                        .overlay {
                            if !isCurrentArticle {
                                ReaderArticleSkeletonView()
                                    .background(palette.canvasBackground)
                            }
                        }
                } else if let errorMessage = model.errorMessage {
                    errorView(errorMessage)
                } else {
                    loadingReader
                }
            } else {
                ReaderWelcomeView(
                    pendingCount: inboxCount,
                    lastRead: readingActivity?.lastRead,
                    onOpenLastRead: onOpenLastRead,
                    onCollect: onCollect,
                    onSearch: onSearch,
                    onCollectHistory: onCollectHistory,
                    onOpenSettings: onOpenSettings
                )
                .overlay(alignment: .topLeading) {
                    HStack(spacing: 8) {
                        if let onShowSidebar {
                            Button(action: onShowSidebar) {
                                Image(systemName: "sidebar.left")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(palette.inkSecondary)
                                    .frame(width: 26, height: 26)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(QiankunjiePlainButtonStyle())
                            .help("显示侧栏")
                            .accessibilityLabel("显示侧栏")
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.leading, showsTrafficLightClearance ? 78 : 14)
                    .padding(.trailing, 14)
                    .frame(height: 48)
                    .background(MainWindowDragArea())
                }
            }
        }
        .background(palette.canvasBackground)
        .onChange(of: userID, initial: true) { _, newValue in
            categorySheetMode = nil
            model.prepareUser(userID: newValue)
        }
        .onChange(of: userID) { _, _ in
            isDeepAnalysisPresented = false
        }
        .onChange(of: selection) { _, _ in
            isDeepAnalysisPresented = false
            readingProgress.progress = 0
            readingProgress.lastPersistedProgress = -1
            markWebContentLoading()
        }
        .onChange(of: model.contentToken) { _, _ in
            markWebContentLoading()
        }
        .onDisappear {
            webReadyFallbackTask?.cancel()
            readingActivity?.flushLastRead()
        }
        .overlay {
            if let selectedImageURL {
                ImageZoomOverlay(url: selectedImageURL) {
                    self.selectedImageURL = nil
                }
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.16), value: selectedImageURL)
        .task(id: selection) {
            categorySheetMode = nil
            if let selection {
                await model.open(
                    selection,
                    loadingDeepAnalysisConcurrently: !selection.isGuest
                )
                if !selection.isGuest {
                    readingActivity?.markRead(articleID: selection.articleID)
                    if let article = model.article {
                        readingActivity?.recordLastRead(
                            articleID: selection.articleID,
                            title: displayTitle(for: article),
                            coverURL: article.coverImage,
                            progress: 0
                        )
                    }
                }
            }
        }
        .onChange(of: model.deepAnalysis?.summary?.status) { oldValue, newValue in
            handleDeepAnalysisStatusChange(from: oldValue, to: newValue)
        }
        .onReceive(NotificationCenter.default.publisher(for: .qiankunjieToggleFavorite)) { _ in
            guard selection != nil else { return }
            requestAction(.favorite)
        }
        .onReceive(NotificationCenter.default.publisher(for: .qiankunjieArchiveArticle)) { _ in
            guard selection != nil else { return }
            isDeepAnalysisPresented = false
            requestAction(.archive)
        }
        .onReceive(NotificationCenter.default.publisher(for: .qiankunjieRefetchArticle)) { _ in
            guard selection != nil else { return }
            requestAction(.refetch)
        }
    }

    private func displayTitle(for article: ReaderArticle) -> String {
        (model.titleOverride ?? article.decodedTitle)?.decodingHTMLEntities ?? "未命名文章"
    }

    /// 顶部 48pt 工具栏保持就位，仅下方画布播放鱼骨动画。
    private var loadingReader: some View {
        VStack(spacing: 0) {
            ReaderLoadingToolbar(
                breadcrumb: breadcrumbTitle,
                isFocusMode: isFocusMode,
                showsTrafficLightClearance: showsTrafficLightClearance,
                onShowSidebar: onShowSidebar,
                onToggleFocus: onToggleFocus
            )
            ReaderArticleSkeletonView()
        }
    }

    private func markWebContentLoading() {
        webReadyFallbackTask?.cancel()
        isWebContentReady = false
        // WKWebView 首帧兜底：极端情况下 didFinish 未回调也不能永远停在骨架。
        webReadyFallbackTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            isWebContentReady = true
        }
    }

    private func markWebContentReady() {
        webReadyFallbackTask?.cancel()
        webReadyFallbackTask = nil
        isWebContentReady = true
    }

    private func reader(_ article: ReaderArticle) -> some View {
        VStack(spacing: 0) {
            ReaderToolbar(
                article: article,
                breadcrumb: "\(breadcrumbTitle) / \(displayTitle(for: article))",
                isGuest: selection?.isGuest == true,
                isDeepAnalysisPresented: isDeepAnalysisPresented,
                deepAnalysisSummary: model.deepAnalysis?.summary,
                hasDeepAnalysisReport: model.deepAnalysis?.report != nil
                    || model.deepAnalysis?.summary?.hasDeepAnalysis == true,
                isDeepAnalysisRunning: isDeepAnalysisRunning,
                isFocusMode: isFocusMode,
                contentWidth: readerContentWidth,
                onContentWidthChange: onReaderContentWidthChange,
                showsReadingControls: !isCollectHistoryContext,
                showsTrafficLightClearance: showsTrafficLightClearance,
                isExportingArticle: isExportingArticle,
                onExportArticle: { action in
                    handleArticleExport(action, article: article)
                },
                onPrepareExportObsidian: {
                    prepareArticleObsidianExport(article: article)
                },
                onShowSidebar: onShowSidebar,
                onToggleFocus: onToggleFocus,
                onShowArticle: {
                    isDeepAnalysisPresented = false
                },
                onShowDeepAnalysis: showDeepAnalysisFromToolbar,
                onRegenerateDeepAnalysis: beginDeepAnalysisGeneration,
                onAction: handleToolbarAction,
                onRename: beginRenaming,
                onCopyTitle: copyCurrentTitle,
                onChangeCategory: beginCategoryChange,
                onShowCategoryReason: presentCategoryReason,
                onExportDeepAnalysis: {
                    prepareDeepAnalysisObsidianExport(article: article)
                },
                onDeleteDeepAnalysis: {
                    isDeleteDeepAnalysisConfirming = true
                }
            )
            // 导出弹窗提升到菜单外部，避免 NSMenu 跟踪期间挂载 alert/sheet。
            .alert(item: $articleExportAlert) { alert in
                if let openURL = alert.openURL {
                    return Alert(
                        title: Text(alert.title),
                        message: Text(alert.detail),
                        primaryButton: .default(Text("立即打开")) {
                            NSWorkspace.shared.open(openURL)
                        },
                        secondaryButton: .cancel(Text("取消"))
                    )
                }
                return Alert(
                    title: Text(alert.title),
                    message: Text(alert.detail),
                    dismissButton: .default(Text("好"))
                )
            }
            .sheet(item: $articleExportObsidianDraft) { draft in
                ObsidianExportSheet(
                    initialDraft: draft,
                    onCancel: {
                        articleExportObsidianDraft = nil
                    },
                    onConfirm: { confirmed in
                        articleExportObsidianDraft = nil
                        exportArticleToObsidian(confirmed, article: article)
                    }
                )
            }

            if showReadingProgressBar, !isDeepAnalysisPresented {
                ReaderProgressTrackObserver(state: readingProgress)
            }

            ZStack {
                articleReader(article)
                    .opacity(isDeepAnalysisPresented ? 0 : 1)
                    .allowsHitTesting(!isDeepAnalysisPresented)
                    .accessibilityHidden(isDeepAnalysisPresented)

                if isDeepAnalysisPresented {
                    deepAnalysisPage(article)
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
        }
        .animation(.easeOut(duration: 0.18), value: isDeepAnalysisPresented)
        .overlay {
            if isDeepAnalysisConfirming {
                DeepAnalysisConfirmationView(
                    articleTitle: displayTitle(for: article),
                    onCancel: { isDeepAnalysisConfirming = false },
                    onConfirm: {
                        isDeepAnalysisConfirming = false
                        beginDeepAnalysisGeneration()
                    }
                )
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.16), value: isDeepAnalysisConfirming)
        .confirmationDialog(
            pendingAction?.confirmationTitle ?? "",
            isPresented: Binding(
                get: { pendingAction != nil },
                set: { isPresented in
                    if !isPresented {
                        pendingAction = nil
                    }
                }
            ),
            titleVisibility: .visible,
            presenting: pendingAction
        ) { action in
            let isSoftDelete = action == ReaderArticleAction.delete
            Button {
                perform(action)
            } label: {
                Text(action.buttonTitle)
                    .foregroundStyle(isSoftDelete ? AnyShapeStyle(.orange) : AnyShapeStyle(.primary))
            }
            if isSoftDelete {
                Button(role: .destructive) {
                    pendingAction = nil
                    isPurgeConfirming = true
                } label: {
                    Text("彻底删除").foregroundStyle(.red)
                }
            }
            Button("取消", role: .cancel) {}
        } message: { action in
            Text(action.confirmationMessage)
        }
        .alert("彻底删除这篇文章？", isPresented: $isPurgeConfirming) {
            Button("彻底删除", role: .destructive) {
                Task {
                    await model.deletePermanent()
                    onLibraryDidChange()
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("正文、媒体和元数据会从服务器彻底清除，此操作无法恢复。")
        }
        .alert("删除深度解析？", isPresented: $isDeleteDeepAnalysisConfirming) {
            Button("删除", role: .destructive) {
                Task {
                    let deleted = await model.deleteDeepAnalysis()
                    if deleted {
                        isDeepAnalysisPresented = false
                        onLibraryDidChange()
                    }
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("这篇文章的全部深度报告版本都会删除，需要重新生成才能恢复。")
        }
        .alert(
            "导出失败",
            isPresented: Binding(
                get: { exportErrorMessage != nil },
                set: { if !$0 { exportErrorMessage = nil } }
            )
        ) {
            Button("关闭", role: .cancel) {}
        } message: {
            Text(exportErrorMessage ?? "")
        }
        .sheet(item: $deepAnalysisObsidianDraft) { draft in
            ObsidianExportSheet(
                initialDraft: draft,
                onCancel: {
                    deepAnalysisObsidianDraft = nil
                },
                onConfirm: { confirmed in
                    deepAnalysisObsidianDraft = nil
                    exportToObsidian(confirmed, article: article)
                }
            )
        }
        .alert(item: $categoryReasonAlert) { alert in
            Alert(
                title: Text("AI 分类依据"),
                message: Text(alert.reason),
                dismissButton: .default(Text("好"))
            )
        }
    }

    private var isDeepAnalysisRunning: Bool {
        let status = model.deepAnalysis?.summary?.status
        return status == "queued" || status == "running"
    }

    private func deepAnalysisPage(_ article: ReaderArticle) -> some View {
        DeepAnalysisInspector.Root(
            record: model.deepAnalysis?.reportRecord,
            summary: model.deepAnalysis?.summary,
            article: DeepAnalysisArticleContext(
                title: displayTitle(for: article),
                author: article.author,
                source: article.source,
                publishTime: article.publishTime,
                coverImageURL: article.coverImage.flatMap(URL.init(string:))
            ),
            offline: false,
            onClose: {
                isDeepAnalysisPresented = false
            },
            onGenerate: {
                beginDeepAnalysisGeneration()
            },
            onRetry: {
                beginDeepAnalysisGeneration()
            },
            onDelete: {
                Task {
                    let deleted = await model.deleteDeepAnalysis()
                    if deleted {
                        isDeepAnalysisPresented = false
                        onLibraryDidChange()
                    }
                }
            },
            showsToolbar: false,
            onExportObsidian: {
                prepareDeepAnalysisObsidianExport(article: article)
            }
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.canvasBackground)
    }

    private func articleReader(_ article: ReaderArticle) -> some View {
        VStack(spacing: 0) {
            if let actionErrorMessage = model.actionErrorMessage {
                Text(actionErrorMessage)
                    .qiankunjieFont(.labelMedium)
                    .foregroundStyle(palette.semanticError)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(palette.subtleFill)
                Rectangle()
                    .fill(palette.hairline)
                    .frame(height: 1)
            }

            ReaderWebView(
                html: model.displayHTML,
                contentToken: model.contentToken,
                savedReadingState: model.savedReadingState,
                baseURL: article.originalURL.flatMap(URL.init(string:)),
                websiteDataStore: webCache.websiteDataStore,
                displayStyle: ReaderContentStyle(
                    font: appFont,
                    contentWidth: readerContentWidth,
                    measure: readerMeasure,
                    colorScheme: colorScheme,
                    themeStyle: themeStyle
                ),
                headerHTML: documentHeader(article),
                onProgressChange: { progress in
                    handleReadingProgress(progress, article: article)
                },
                onDeepAnalysisRequest: {
                    openDeepAnalysisFromDocument()
                },
                onContentReady: markWebContentReady,
                onReadingStateChange: { state, contentToken in
                    model.updateReadingState(state, contentToken: contentToken)
                },
                onImageSelected: { url in
                    selectedImageURL = url
                }
            )
            .frame(minHeight: 0)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            // WKWebView 首帧就绪前覆盖鱼骨动画，150ms 柔和淡出消除空白闪烁。
            .overlay {
                if !isWebContentReady {
                    ReaderArticleSkeletonView()
                        .transition(.opacity)
                        .allowsHitTesting(false)
                }
            }
            .animation(.easeOut(duration: 0.15), value: isWebContentReady)
        }
        .sheet(item: $categorySheetMode) { mode in
            ReaderCategoryPickerContainer(
                model: model,
                categoryCatalog: categoryCatalog,
                userID: userID,
                currentCategoryID: article.category?.id,
                mode: mode,
                onDismiss: { categorySheetMode = nil }
            )
        }
        .overlay {
            if isRenaming {
                renameSheet
            }
        }
    }

    private func documentHeader(_ article: ReaderArticle) -> String {
        headerCache.header(for: documentHeaderKey(article)) {
            buildDocumentHeader(article)
        }
    }

    /// 只把真正影响头部 HTML 的字段编进 key；同一 key 下滚动或选中变化不会重跑正则。
    private func documentHeaderKey(_ article: ReaderArticle) -> String {
        let summary = article.aiSummary?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return [
            displayTitle(for: article),
            article.source ?? "",
            article.author ?? "",
            "\(article.publishTime?.timeIntervalSince1970 ?? -1)",
            "\(article.createdAt?.timeIntervalSince1970 ?? -1)",
            article.category?.name ?? article.aiCategory ?? "",
            article.detail.aiStatus ?? "",
            summary,
            article.aiTags.joined(separator: ","),
            model.deepAnalysis?.summary?.status ?? "",
            model.deepAnalysis?.report != nil ? "1" : "0",
            model.deepAnalysis?.summary?.hasDeepAnalysis == true ? "1" : "0",
            selection?.isGuest == true ? "guest" : "member",
        ].joined(separator: "\u{1F}")
    }

    private func buildDocumentHeader(_ article: ReaderArticle) -> String {
        let title = displayTitle(for: article)
        let summary = article.aiSummary?.trimmingCharacters(in: .whitespacesAndNewlines)
        let summaryStatus = model.deepAnalysis?.summary?.status
        let hasReport = model.deepAnalysis?.report != nil
            || model.deepAnalysis?.summary?.hasDeepAnalysis == true
        let isGuest = selection?.isGuest == true

        let deepTitle: String?
        if isGuest {
            deepTitle = nil
        } else if hasReport {
            deepTitle = "查看完整深度解析 →"
        } else if summaryStatus == "queued" || summaryStatus == "running" {
            deepTitle = "深度解析生成中…"
        } else {
            deepTitle = "生成深度解析 →"
        }

        return ReaderDocumentComposer.headerHTML(
            ReaderDocumentComposer.Header(
                title: title,
                source: article.source,
                author: article.author,
                publishTime: article.publishTime ?? article.createdAt,
                category: article.category?.name ?? article.aiCategory,
                readingMinutes: ReaderDocumentComposer.readingMinutes(
                    html: article.detail.contentHTML ?? ""
                ),
                aiSummary: summary?.isEmpty == false ? summary : nil,
                aiStatus: article.detail.aiStatus,
                aiTags: article.aiTags,
                deepAnalysisTitle: deepTitle,
                deepAnalysisURL: deepTitle == nil ? nil : ReaderDocumentComposer.deepAnalysisLink
            )
        )
    }

    private func handleReadingProgress(_ progress: Double, article: ReaderArticle) {
        readingProgress.progress = progress
        guard selection?.isGuest != true,
              let selection,
              abs(progress - readingProgress.lastPersistedProgress) >= 0.02
                || progress == 0
                || progress == 1
        else { return }

        readingProgress.lastPersistedProgress = progress
        readingActivity?.recordLastRead(
            articleID: selection.articleID,
            title: displayTitle(for: article),
            coverURL: article.coverImage,
            progress: progress
        )
    }

    private func openDeepAnalysisFromDocument() {
        if isDeepAnalysisRunning, model.deepAnalysis?.report == nil {
            isDeepAnalysisPresented = true
            return
        }
        requestAction(.deepAnalysis)
    }

    private func showDeepAnalysisFromToolbar() {
        if isDeepAnalysisPresented {
            isDeepAnalysisPresented = false
            return
        }

        let hasReport = model.deepAnalysis?.report != nil
            || model.deepAnalysis?.summary?.hasDeepAnalysis == true
        if hasReport || isDeepAnalysisRunning {
            isDeepAnalysisPresented = true
            if model.deepAnalysis?.report == nil {
                Task { await model.loadDeepAnalysisForCurrentArticle() }
            }
        } else {
            isDeepAnalysisConfirming = true
        }
    }

    private func beginRenaming() {
        guard selection?.isGuest != true else { return }
        isDeepAnalysisPresented = false
        renameDraft = (model.titleOverride ?? model.article?.decodedTitle)?.decodingHTMLEntities ?? ""
        isRenaming = true
    }

    private func copyCurrentTitle() {
        let title = (model.titleOverride ?? model.article?.decodedTitle)?.decodingHTMLEntities ?? ""
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(title, forType: .string)
    }

    private func beginCategoryChange() {
        guard selection?.isGuest != true, model.article?.isArchived == true else { return }
        isDeepAnalysisPresented = false
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(60))
            categorySheetMode = .move
        }
    }

    private func presentCategoryReason() {
        guard let article = model.article else { return }
        let presentation = ReaderCategoryReasonPresentation(
            categoryResult: article.categoryResult
        )
        guard let reason = presentation.reason else { return }
        categoryReasonAlert = CategoryReasonAlert(reason: reason)
    }

    private func handleArticleExport(_ action: ArticleExportAction, article: ReaderArticle) {
        guard action != .obsidian else {
            prepareArticleObsidianExport(article: article)
            return
        }
        isExportingArticle = true
        Task { @MainActor in
            defer { isExportingArticle = false }
            do {
                let completion = try await ArticleExportCoordinator()
                    .perform(action, article: article)
                if let completion {
                    await presentArticleExportCompletion(completion)
                }
            } catch is CancellationError {
                return
            } catch {
                articleExportAlert = .error(error.localizedDescription)
            }
        }
    }

    private func prepareArticleObsidianExport(article: ReaderArticle) {
        articleExportObsidianDraft = .lastUsed(
            articleTitle: displayTitle(for: article),
            settingsStore: ObsidianExportSettingsStore()
        )
    }

    private func exportArticleToObsidian(_ draft: ObsidianExportDraft, article: ReaderArticle) {
        isExportingArticle = true
        Task { @MainActor in
            defer { isExportingArticle = false }
            do {
                let completion = try await ArticleExportCoordinator()
                    .exportToObsidian(draft, article: article)
                await presentArticleExportCompletion(completion)
            } catch is CancellationError {
                return
            } catch {
                articleExportAlert = .error(error.localizedDescription)
            }
        }
    }

    private func presentArticleExportCompletion(_ completion: ArticleExportCompletion) async {
        switch completion.presentation {
        case .openPrompt(let url):
            articleExportAlert = .success(url)
        case .notification(_, let body):
            await ArticleExportNotificationService().notifyCopySuccess(body)
        }
    }

    private func prepareDeepAnalysisObsidianExport(article: ReaderArticle) {
        deepAnalysisObsidianDraft = .lastUsed(
            articleTitle: displayTitle(for: article),
            settingsStore: ObsidianExportSettingsStore()
        )
    }

    private func exportToObsidian(_ draft: ObsidianExportDraft, article: ReaderArticle) {
        Task { @MainActor in
            do {
                let completion = try await ArticleExportCoordinator()
                    .exportToObsidian(draft, article: article)
                if case .file(let url) = completion,
                   let markdown = model.deepAnalysis?.reportRecord?.reportMarkdown?
                    .trimmingCharacters(in: .whitespacesAndNewlines),
                   !markdown.isEmpty {
                    try appendReportMarkdown(markdown, to: url)
                }
            } catch is CancellationError {
                return
            } catch {
                exportErrorMessage = error.localizedDescription
            }
        }
    }

    private func appendReportMarkdown(_ markdown: String, to url: URL) throws {
        let handle = try FileHandle(forWritingTo: url)
        defer { try? handle.close() }
        try handle.seekToEnd()
        let separator = "\n\n---\n\n# 深度解析\n\n"
        try handle.write(contentsOf: Data(separator.utf8))
        try handle.write(contentsOf: Data(markdown.utf8))
    }

    private var renameSheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("修改文章标题")
                .font(.headline)
            TextEditor(text: $renameDraft)
                .font(.body)
                .scrollContentBackground(.hidden)
                .padding(8)
                .frame(height: 110)
                .background(
                    RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                        .fill(palette.elevatedSurface)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                        .strokeBorder(palette.hairlineStrong)
                }
            HStack {
                Text("\(renameDraft.count)/300")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("取消") {
                    isRenaming = false
                }
                .keyboardShortcut(.cancelAction)
                Button("保存") {
                    Task {
                        await model.rename(title: renameDraft)
                        onLibraryDidChange()
                        isRenaming = false
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(renameDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || renameDraft.count > 300)
            }
        }
        .padding(20)
        .frame(width: 480)
        .background {
            RoundedRectangle(cornerRadius: QiankunjieRadius.sheet, style: .continuous)
                .fill(palette.elevatedSurface)
                .shadow(color: .black.opacity(0.25), radius: 24)
        }
        .overlay {
            RoundedRectangle(cornerRadius: QiankunjieRadius.sheet, style: .continuous)
                .strokeBorder(palette.hairlineStrong)
        }
        .padding(40)
    }

    private func errorView(_ message: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle")
                .font(.title2)
                .foregroundStyle(palette.semanticError)
            Text(message)
                .qiankunjieFont(.bodyMedium)
                .multilineTextAlignment(.center)
            Button("重试") {
                guard let selection else {
                    return
                }
                Task {
                    await model.open(selection)
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(24)
    }

    /// 报告页复用同一条工具栏；归档要先回到文章页，分类弹窗才有宿主视图。
    private func handleToolbarAction(_ action: ReaderArticleAction) {
        if action == .archive {
            isDeepAnalysisPresented = false
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(80))
                categorySheetMode = .archive
            }
            return
        }
        requestAction(action)
    }

    private func requestAction(_ action: ReaderArticleAction) {
        switch action {
        case .favorite:
            perform(action)
        case .archive:
            // 归档前先选分类，或明确交给 AI 判断。
            categorySheetMode = .archive
        case .deepAnalysis:
            switch DeepAnalysisEntryAction.of(
                summary: model.deepAnalysis?.summary,
                hasReport: model.deepAnalysis?.report != nil
            ) {
            case .viewReport:
                isDeepAnalysisPresented = true
                Task { await model.loadDeepAnalysisForCurrentArticle() }
            case .confirmGeneration:
                isDeepAnalysisConfirming = true
            }
        default:
            pendingAction = action
        }
    }

    private func perform(_ action: ReaderArticleAction) {
        pendingAction = nil
        model.onDeleted = onClose

        Task {
            switch action {
            case .favorite:
                await model.toggleFavorite()
            case .archive:
                await model.archive()
            case .inbox:
                await model.moveToInbox()
            case .publish:
                await model.publish()
            case .unpublish:
                await model.unpublish()
            case .refetch:
                await model.refetch()
            case .regenerateAI:
                await model.regenerateAI()
            case .deepAnalysis:
                beginDeepAnalysisGeneration()
                return
            case .delete:
                await model.delete()
                return
            case .deletePermanent:
                await model.deletePermanent()
                return
            case .openOriginal(let url):
                if ReaderNavigationPolicy.decision(for: url) == .openExternally {
                    NSWorkspace.shared.open(url)
                }
                return
            }

            // 归档和移回收件箱已经通过分类回调刷新列表，避免再次重复加载。
            if action != .inbox, action != .archive, model.actionErrorMessage == nil {
                onLibraryDidChange()
            }
        }
    }

    private func beginDeepAnalysisGeneration() {
        guard let articleID = selection?.articleID else { return }
        isDeepAnalysisPresented = false
        let articleTitle = model.titleOverride ?? model.article?.title
        Task {
            let submitted = await model.submitDeepAnalysis()
            if submitted {
                DeepAnalysisBackgroundMonitor.shared.start(
                    articleID: articleID,
                    articleTitle: articleTitle,
                    client: networkClient
                )
                await DeepAnalysisNotificationService.shared.prepare()
            } else {
                await DeepAnalysisNotificationService.shared.notify(
                    .failed(articleTitle: articleTitle),
                    articleID: articleID
                )
            }
        }
    }

    private func handleDeepAnalysisStatusChange(from oldStatus: String?, to newStatus: String?) {
        guard oldStatus != newStatus else { return }
        let wasActive = oldStatus == "queued" || oldStatus == "running"
        let isActive = newStatus == "queued" || newStatus == "running"
        if oldStatus != nil, wasActive || isActive {
            onLibraryDidChange()
        }
    }
}

/// 加载态的 48pt 顶栏：保持与正式工具栏一致的高度和交通灯避让，
/// 只把正文区域交给鱼骨动画，避免切换文章时顶部整条跳动。
private struct ReaderLoadingToolbar: View {
    let breadcrumb: String
    let isFocusMode: Bool
    let showsTrafficLightClearance: Bool
    let onShowSidebar: (() -> Void)?
    let onToggleFocus: () -> Void
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        HStack(spacing: 10) {
            if let onShowSidebar {
                Button(action: onShowSidebar) {
                    Image(systemName: "sidebar.left")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(palette.inkSecondary)
                        .frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(QiankunjiePlainButtonStyle())
                .help("显示侧栏")
                .accessibilityLabel("显示侧栏")
            }

            Button(action: onToggleFocus) {
                Image(systemName: isFocusMode
                    ? "arrow.down.right.and.arrow.up.left"
                    : "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(palette.inkSecondary)
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(QiankunjiePlainButtonStyle())
            .help(isFocusMode ? "退出专注模式（⌘\\）" : "专注模式（⌘\\）")
            .accessibilityLabel(isFocusMode ? "退出专注模式" : "进入专注模式")

            Text(breadcrumb)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.inkMuted)
                .lineLimit(1)
                .truncationMode(.tail)
                .layoutPriority(1)

            Spacer(minLength: 12)

            ProgressView()
                .controlSize(.small)
        }
        .padding(.leading, showsTrafficLightClearance ? 78 : 14)
        .padding(.trailing, 14)
        .frame(height: 48)
        .background(palette.canvasBackground)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(palette.hairline)
                .frame(height: 1)
        }
    }
}

private struct CategoryReasonAlert: Identifiable {
    let reason: String
    var id: String { reason }
}

enum ReaderCategorySheetMode: String, Identifiable {
    case archive
    case move

    var id: String { rawValue }

    var title: String {
        switch self {
        case .archive: "归档并分类"
        case .move: "修改分类"
        }
    }

    var subtitle: String {
        switch self {
        case .archive: "分类只用于归档文章"
        case .move: "选择分类，或让 AI 判断"
        }
    }

    func selectedCategoryID(currentCategoryID: Int?) -> Int? {
        switch self {
        case .archive: nil
        case .move: currentCategoryID
        }
    }
}

enum ReaderCategoryOperation {
    case archive
    case move
    case classify
}

enum ReaderCategoryOutcomeMapper {
    static func outcome(
        succeeded: Bool,
        error: AppError?,
        message: String?,
        operation: ReaderCategoryOperation
    ) -> CategoryAssignmentOutcome {
        if succeeded {
            return .success(succeededCount: 1, skippedCount: 0)
        }

        if case let .categoryUnavailable(errorMessage) = error {
            let displayMessage = message ?? errorMessage
            return .categoryUnavailable(message: displayMessage)
        }

        let fallbackMessage = error == .contentUnavailable ? "请求的文章不可用" : "分类失败"
        let displayMessage = message ?? fallbackMessage
        if error == .contentUnavailable {
            return .contentUnavailable(message: displayMessage)
        }
        return .failure(message: displayMessage)
    }
}

@MainActor
private struct ReaderCategoryPickerContainer: View {
    let model: ReaderModel
    let categoryCatalog: CategoryCatalogModel
    let userID: Int?
    let currentCategoryID: Int?
    let mode: ReaderCategorySheetMode
    let onDismiss: () -> Void

    @State private var pickerModel: CategoryPickerModel

    init(
        model: ReaderModel,
        categoryCatalog: CategoryCatalogModel,
        userID: Int?,
        currentCategoryID: Int?,
        mode: ReaderCategorySheetMode,
        onDismiss: @escaping () -> Void
    ) {
        self.model = model
        self.categoryCatalog = categoryCatalog
        self.userID = userID
        self.currentCategoryID = currentCategoryID
        self.mode = mode
        self.onDismiss = onDismiss
        _pickerModel = State(initialValue: CategoryPickerModel(
            catalog: categoryCatalog,
            selectedCategoryID: mode.selectedCategoryID(
                currentCategoryID: currentCategoryID
            ),
            targetCount: 1
        ))
    }

    var body: some View {
        CategoryPickerContent(
            model: pickerModel,
            title: mode.title,
            subtitle: mode.subtitle,
            onSelectCategory: { category in
                await 分配(category)
            },
            onSelectAI: {
                await 交给AI判断()
            },
            onDismiss: onDismiss
        )
    }

    private func 分配(_ category: ArticleCategory) async -> CategoryAssignmentOutcome {
        let succeeded: Bool
        let operation: ReaderCategoryOperation
        switch mode {
        case .archive:
            operation = .archive
            succeeded = await model.archive(categoryID: category.id)
        case .move:
            operation = .move
            succeeded = await model.moveToCategory(category.id)
        }
        if succeeded, categoryCatalog.userID == userID {
            categoryCatalog.recordRecent(categoryID: category.id)
        }
        return 完成结果(succeeded: succeeded, operation: operation)
    }

    private func 交给AI判断() async -> CategoryAssignmentOutcome {
        let succeeded: Bool
        let operation: ReaderCategoryOperation
        switch mode {
        case .archive:
            operation = .archive
            succeeded = await model.archive()
        case .move:
            operation = .classify
            succeeded = await model.classifyArticle()
        }
        return 完成结果(succeeded: succeeded, operation: operation)
    }

    private func 完成结果(
        succeeded: Bool,
        operation: ReaderCategoryOperation
    ) -> CategoryAssignmentOutcome {
        let outcome = ReaderCategoryOutcomeMapper.outcome(
            succeeded: succeeded,
            error: model.actionError,
            message: model.actionErrorMessage,
            operation: operation
        )
        return outcome
    }
}
private struct ImageZoomOverlay: View {
    let url: URL
    let onClose: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @State private var scale: CGFloat = 1
    @State private var gestureStartScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var gestureStartOffset: CGSize = .zero
    @State private var isDownloading = false
    @State private var downloadErrorMessage: String?
    @State private var scrollWheelMonitor: Any?
    private let minimumScale: CGFloat = 1
    private let maximumScale: CGFloat = 6

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.opacity(0.86)
                .ignoresSafeArea()
                .onTapGesture(perform: onClose)

            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFit()
                default:
                    VStack(spacing: 10) {
                        ProgressView()
                            .controlSize(.large)
                        Text("正在加载图片")
                            .font(.callout)
                            .foregroundStyle(.white.opacity(0.72))
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(32)
            .scaleEffect(scale)
            .offset(offset)
            .gesture(imageZoomGesture)
            .onTapGesture(count: 2) {
                resetZoom()
            }

            previewControls

            if let downloadErrorMessage {
                Text(downloadErrorMessage)
                    .font(.callout)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: QiankunjieRadius.control))
                    .padding(.bottom, 68)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .allowsHitTesting(false)
            }

            Button {
                onClose()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(Color.black.opacity(0.65), in: Circle())
                    .overlay {
                        Circle()
                            .strokeBorder(.white.opacity(0.22), lineWidth: 1)
                    }
            }
            .buttonStyle(QiankunjiePlainButtonStyle())
            .keyboardShortcut(.cancelAction)
            .padding(18)
            .help("关闭图片预览")
        }
        .onChange(of: scale) { _, newValue in
            if newValue <= minimumScale {
                offset = .zero
                gestureStartOffset = .zero
            }
        }
        .onAppear {
            installScrollWheelMonitor()
        }
        .onDisappear {
            removeScrollWheelMonitor()
        }
    }

    private var previewControls: some View {
        HStack(spacing: 8) {
            controlButton("minus.magnifyingglass", help: "缩小") {
                setScale(gestureStartScale - 0.5)
            }
            .disabled(scale <= minimumScale)

            Text("\(Int((scale * 100).rounded()))%")
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(.white)
                .frame(minWidth: 44)

            controlButton("plus.magnifyingglass", help: "放大") {
                setScale(gestureStartScale + 0.5)
            }
            .disabled(scale >= maximumScale)

            controlButton("arrow.counterclockwise", help: "重置缩放") {
                resetZoom()
            }
            .disabled(scale == minimumScale && offset == .zero)

            Divider()
                .frame(height: 18)
                .background(.white.opacity(0.28))

            controlButton("square.and.arrow.down", help: "下载图片") {
                Task { await downloadImage() }
            }
            .disabled(isDownloading)
        }
        .padding(6)
        .background(.black.opacity(0.62), in: RoundedRectangle(cornerRadius: QiankunjieRadius.card))
        .overlay {
            RoundedRectangle(cornerRadius: QiankunjieRadius.card)
                .strokeBorder(.white.opacity(0.16))
        }
        .padding(.top, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .allowsHitTesting(true)
    }

    private func controlButton(
        _ systemImage: String,
        help: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            if isDownloading && systemImage == "square.and.arrow.down" {
                ProgressView()
                    .controlSize(.small)
            } else {
                Image(systemName: systemImage)
                    .font(.system(size: 13, weight: .medium))
            }
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .foregroundStyle(.white)
        .frame(width: 28, height: 28)
        .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: QiankunjieRadius.control))
        .help(help)
        .accessibilityLabel(help)
    }

    private func setScale(_ value: CGFloat) {
        let newScale = min(max(value, minimumScale), maximumScale)
        withAnimation(.easeOut(duration: 0.16)) {
            scale = newScale
            if newScale <= minimumScale {
                offset = .zero
            }
        }
        gestureStartScale = scale
    }

    private func resetZoom() {
        withAnimation(.easeOut(duration: 0.18)) {
            scale = minimumScale
            offset = .zero
        }
        gestureStartScale = scale
    }

    private var imageZoomGesture: some Gesture {
        SimultaneousGesture(
            MagnificationGesture()
                .onChanged { value in
                    setScale(gestureStartScale * value)
                }
                .onEnded { _ in
                    gestureStartScale = scale
                },
            DragGesture()
                .onChanged { value in
                    guard scale > minimumScale else { return }
                    offset = CGSize(
                        width: gestureStartOffset.width + value.translation.width,
                        height: gestureStartOffset.height + value.translation.height
                    )
                }
                .onEnded { _ in
                    gestureStartOffset = offset
                }
        )
    }

    private func installScrollWheelMonitor() {
        guard scrollWheelMonitor == nil else { return }

        scrollWheelMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
            let deltaY = event.scrollingDeltaY
            // 缩放浮层覆盖整个阅读器窗口；用事件所属窗口自身在屏幕坐标中的 frame
            // 判断命中，避免把 NSEvent.mouseLocation 与 SwiftUI .global 坐标系直接比较。
            let shouldZoom = MainActor.assumeIsolated {
                guard let window = event.window, window.isVisible else { return false }
                return window.frame.contains(NSEvent.mouseLocation)
            }

            guard shouldZoom else { return event }
            applyScroll(deltaY)
            return nil
        }
    }

    private func removeScrollWheelMonitor() {
        if let scrollWheelMonitor {
            NSEvent.removeMonitor(scrollWheelMonitor)
            self.scrollWheelMonitor = nil
        }
    }

    private func applyScroll(_ deltaY: CGFloat) {
        let zoomFactor = 1 + deltaY * 0.002
        let newScale = min(
            max(scale * zoomFactor, minimumScale),
            maximumScale
        )

        scale = newScale
        gestureStartScale = newScale
        if newScale <= minimumScale {
            offset = .zero
            gestureStartOffset = .zero
        }
    }

    private func downloadImage() async {
        guard !isDownloading else { return }
        isDownloading = true
        downloadErrorMessage = nil
        defer { isDownloading = false }

        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard
                let httpResponse = response as? HTTPURLResponse,
                (200..<300).contains(httpResponse.statusCode)
            else {
                throw AppError.server
            }

            let panel = NSSavePanel()
            panel.canCreateDirectories = true
            panel.nameFieldStringValue = ReaderImageDownload.suggestedFilename(for: url)
            panel.allowedContentTypes = [UTType(filenameExtension: url.pathExtension) ?? .data]

            guard panel.runModal() == .OK, let destination = panel.url else {
                return
            }

            try data.write(to: destination, options: .atomic)
            NSWorkspace.shared.activateFileViewerSelecting([destination])
        } catch {
            downloadErrorMessage = "图片下载失败：\(error.localizedDescription)"
        }
    }
}

@MainActor
enum ReaderImageDownload {
    static func suggestedFilename(for url: URL) -> String {
        let pathExtension = url.pathExtension.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallbackExtension = pathExtension.isEmpty ? "jpg" : pathExtension
        let baseName = safeExportFileName(
            url.deletingPathExtension().lastPathComponent,
            fallback: "图片"
        )

        return "\(baseName).\(fallbackExtension)"
    }
}
