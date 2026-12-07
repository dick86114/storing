import AppKit
import QiankunjieCore
import QiankunjieDesignSystem
import QiankunjieLibrary
import SwiftUI

extension ArticleCard {
    var searchSectionNames: String {
        var names: [String] = []

        if isPublished || publicID != nil {
            names.append("已发布")
        }
        if isArchived {
            names.append("归档")
        }
        if isFavorited {
            names.append("收藏")
        }
        if !isArchived && !isFavorited {
            names.append("收件箱")
        }

        return names.joined(separator: " · ")
    }

    var hasDeepAnalysisEntry: Bool {
        guard let deepAnalysis else { return false }
        return deepAnalysis.hasDeepAnalysis
            || ["queued", "running", "succeeded", "failed"].contains(deepAnalysis.status)
    }
}

extension LibraryModel {
    /// 后端暂无“深度报告”列表视图，侧栏深度解析以已加载的收件箱文章做本地筛选。
    var deepAnalysisArticles: [ArticleCard] {
        articles.filter(\.hasDeepAnalysisEntry)
    }
}

enum ArticleListContentFilter: Equatable, Sendable {
    case all
    case deepAnalysis

    func apply(to articles: [ArticleCard]) -> [ArticleCard] {
        switch self {
        case .all: articles
        case .deepAnalysis: articles.filter(\.hasDeepAnalysisEntry)
        }
    }
}

private struct ContextBulkActionRequest: Identifiable {
    let action: BulkToolbarAction
    let targetArticleID: Int?

    var id: String {
        "\(action)-\(targetArticleID.map(String.init) ?? "bulk")"
    }
}

struct CompactArticleListView: View {
    @Bindable var model: LibraryModel
    @Bindable var categoryCatalog: CategoryCatalogModel
    let readingActivity: ReadingActivityStore
    let selectedCategoryID: Int?
    let onSelectCategory: (Int?) -> Void
    @Binding var selection: Int?
    @Binding var presentationMode: ArticleListPresentationMode
    var listTitle: String? = nil
    var contentFilter: ArticleListContentFilter = .all
    var onSearch: () -> Void = {}
    @Environment(\.qiankunjiePalette) private var palette
    @Environment(\.colorScheme) private var colorScheme
    @State private var contextBulkAction: ContextBulkActionRequest?
    @State private var contextBulkCategoryRequest: BulkCategoryRequest?
    @State private var contextObsidianArticleID: Int?
    @State private var isContextObsidianSheetPresented = false
    @State private var resultToast: String?

    private let paginationPreviewCount = 6
    private let layoutMetrics = CompactArticleListLayoutMetrics()

    var body: some View {
        VStack(spacing: 0) {
            LibraryToolbar(
                model: model,
                categoryCatalog: categoryCatalog,
                selectedCategoryID: selectedCategoryID,
                onSelectCategory: onSelectCategory,
                presentationMode: $presentationMode,
                title: listTitle ?? model.view.title,
                displayedCount: contentFilter == .deepAnalysis
                    ? displayedArticles.count
                    : nil,
                onSearch: onSearch,
                onCopyOriginalLinks: {
                    copyOriginalLinks(selectedArticles())
                }
            )
            Rectangle()
                .fill(palette.hairline)
                .frame(height: 1)
            content
                .statusToast(message: $resultToast)
        }
        .background(palette.listBackground)
        .onChange(of: model.bulkResult) { _, result in
            guard let result else { return }
            // 成功（含跳过）用弱提醒；有失败/异常时保留结果，交给下面的弹窗。
            guard result.issues.isEmpty else { return }
            resultToast = successSummary(result)
            model.clearBulkResult()
        }
        .alert(
            "操作失败",
            isPresented: Binding(
                get: { model.bulkResult?.issues.isEmpty == false },
                set: { isPresented in
                    if !isPresented {
                        model.clearBulkResult()
                    }
                }
            )
        ) {
            Button("关闭", role: .cancel) {
                model.clearBulkResult()
            }
        } message: {
            Text(failureMessage)
        }
        .confirmationDialog(
            contextBulkAction.map {
                BulkToolbarPolicy.confirmation(
                    for: $0.action,
                    selectedCount: contextSelectedCount(for: $0)
                ).title
            } ?? "确认操作",
            isPresented: Binding(
                get: { contextBulkAction != nil },
                set: { isPresented in
                    if !isPresented { contextBulkAction = nil }
                }
            ),
            presenting: contextBulkAction
        ) { request in
            let copy = BulkToolbarPolicy.confirmation(
                for: request.action,
                selectedCount: contextSelectedCount(for: request)
            )
            Button(copy.confirmTitle, role: copy.isDestructive ? .destructive : nil) {
                contextBulkAction = nil
                Task {
                    if let articleID = request.targetArticleID {
                        await model.runArticleToolbarAction(request.action, articleID: articleID)
                    } else {
                        await model.runBulkToolbarAction(request.action)
                    }
                }
            }
            Button("取消", role: .cancel) {}
        } message: { request in
            Text(BulkToolbarPolicy.confirmation(
                for: request.action,
                selectedCount: contextSelectedCount(for: request)
            ).message)
        }
        .sheet(item: $contextBulkCategoryRequest) { request in
            BulkCategorySelectionSheet(
                model: model,
                catalog: categoryCatalog,
                request: request
            )
        }
        .sheet(isPresented: $isContextObsidianSheetPresented) {
            ObsidianExportSheet(
                initialDraft: .lastUsed(
                    articleTitle: "批量导出",
                    settingsStore: ObsidianExportSettingsStore()
                ),
                onCancel: {
                    isContextObsidianSheetPresented = false
                },
                onConfirm: { draft in
                    isContextObsidianSheetPresented = false
                    saveLastUsedSelection(draft)
                    let targetArticleID = contextObsidianArticleID
                    contextObsidianArticleID = nil
                    Task {
                        if let targetArticleID {
                            await model.runArticleToolbarAction(
                                .bulkObsidian,
                                articleID: targetArticleID,
                                obsidianDestination: draft.directoryURL
                            )
                        } else {
                            await model.runBulkToolbarAction(
                                .bulkObsidian,
                                obsidianDestination: draft.directoryURL
                            )
                        }
                    }
                },
                showsTitle: false,
                subtitle: "已选 \(model.bulkSelection.count) 篇文章"
            )
        }
    }

    private var displayedArticles: [ArticleCard] {
        contentFilter.apply(to: model.articles)
    }

    private var content: some View {
        Group {
            if contentFilter == .deepAnalysis,
               displayedArticles.isEmpty,
               model.displayState != .loading,
               model.displayState != .error {
                filteredEmptyView
            } else {
                switch model.displayState {
                case .loading:
                    loadingView
                case .empty:
                    emptyView
                case .error:
                    errorView
                case .content:
                    articleList
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var filteredEmptyView: some View {
        VStack(spacing: 12) {
            Image(systemName: "sparkles")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(palette.accentGold)
                .frame(width: 64, height: 64)
                .background(palette.accentSoftPill, in: Circle())
            Text("还没有深度解析")
                .qiankunjieFont(.listTitle)
                .foregroundStyle(palette.inkPrimary)
            Text("在阅读器里生成深度报告后，会在这里集中出现。")
                .qiankunjieFont(.uiBody)
                .foregroundStyle(palette.inkSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)
        }
    }

    /// 成功结果的弱提醒文案（不需要用户确认）。
    private func successSummary(_ result: NativeBulkResult) -> String {
        var parts = ["成功 \(result.succeededCount) 篇"]
        if result.skippedCount > 0 {
            parts.append("跳过 \(result.skippedCount) 篇")
        }
        if let exportURL = model.bulkExportURL {
            parts.append("已保存到 \(exportURL.lastPathComponent)")
        }
        return parts.joined(separator: " · ")
    }

    /// 失败/异常的详细文案（弹窗里展示，需要用户自行关闭）。
    private var failureMessage: String {
        guard let result = model.bulkResult else { return "" }

        var lines = [
            "成功 \(result.succeededCount) 篇 · 跳过 \(result.skippedCount) 篇 · 失败 \(result.failedCount) 篇"
        ]
        for issue in result.issues {
            let message = issue.message ?? "未知原因"
            lines.append("ID \(issue.articleID)：\(issue.code) · \(message)")
        }
        if let exportURL = model.bulkExportURL {
            lines.append("已保存：\(exportURL.path)")
        }
        return lines.joined(separator: "\n")
    }

    private func hasOriginalLink(_ article: ArticleCard) -> Bool {
        article.originalURL?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
    }

    /// 当前批量选择里的文章（按列表顺序）。
    private func selectedArticles() -> [ArticleCard] {
        model.articles.filter { model.bulkSelection.contains($0.id) }
    }

    /// 复制一或多篇文章的原文链接（多条按行拼接），并用弱提醒反馈。
    private func copyOriginalLinks(_ articles: [ArticleCard]) {
        let links = articles
            .compactMap { $0.originalURL?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        guard !links.isEmpty else { return }

        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(links.joined(separator: "\n"), forType: .string)
        resultToast = links.count == 1 ? "已复制原文链接" : "已复制 \(links.count) 条原文链接"
    }

    @ViewBuilder
    private func contextMenuButton(
        _ action: BulkToolbarAction,
        targetArticleID: Int?
    ) -> some View {
        Button(BulkToolbarPolicy.menuTitle(for: action)) {
            switch action {
            case .archive:
                contextBulkCategoryRequest = BulkCategoryRequest(
                    purpose: .archive,
                    targetArticleID: targetArticleID
                )
            case .setCategory:
                contextBulkCategoryRequest = BulkCategoryRequest(
                    purpose: .setCategory,
                    targetArticleID: targetArticleID
                )
            case .bulkObsidian:
                contextObsidianArticleID = targetArticleID
                isContextObsidianSheetPresented = true
            default:
                contextBulkAction = ContextBulkActionRequest(
                    action: action,
                    targetArticleID: targetArticleID
                )
            }
        }
    }

    private var articleList: some View {
        ThinScrollView {
            LazyVStack(spacing: 8) {
                ForEach(
                    Array(displayedArticles.enumerated()),
                    id: \.element.id
                ) { index, article in
                    Group {
                        if presentationMode == .card {
                            articleCard(article)
                        } else {
                            articleRow(article)
                        }
                    }
                    .contextMenu {
                        let operatesOnCurrentSelection = model.isBulkSelecting
                            && !model.bulkSelection.isEmpty
                            && model.bulkSelection.contains(article.id)
                        let targetArticleID = operatesOnCurrentSelection ? nil : article.id
                        let targetArticle = operatesOnCurrentSelection ? nil : article

                        Button(
                            operatesOnCurrentSelection
                                ? "复制选中文章原文链接"
                                : "复制原文链接"
                        ) {
                            copyOriginalLinks(
                                operatesOnCurrentSelection ? selectedArticles() : [article]
                            )
                        }
                        .disabled(
                            operatesOnCurrentSelection
                                ? selectedArticles().isEmpty
                                : !hasOriginalLink(article)
                        )

                        ForEach(
                            BulkArticlePolicy.actionGroups(for: model.view),
                            id: \.self
                        ) { group in
                            Divider()

                            ForEach(
                                BulkArticlePolicy.actions(
                                    in: group,
                                    for: targetArticle.map { [$0] } ?? selectedArticles(),
                                    view: model.view
                                ),
                                id: \.self
                            ) { action in
                                contextMenuButton(action, targetArticleID: targetArticleID)
                            }
                        }
                    }
                    .onAppear {
                        if index >= displayedArticles.count - paginationPreviewCount {
                            Task {
                                await model.loadMore()
                            }
                        }
                    }
                }

                if model.isLoadingMore {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text("正在加载更多")
                    }
                    .qiankunjieFont(.metaCaption)
                    .foregroundStyle(palette.inkMuted)
                    .padding(.vertical, 8)
                }
            }
            .padding(.leading, 12)
            .padding(.trailing, 8)
            .padding(.vertical, 10)
        }
        .task(id: model.articles.map(\.id)) {
            ArticleCoverImageCache.shared.prefetch(
                displayedArticles.compactMap { article in
                    article.coverImage.flatMap(URL.init(string:))
                }
            )
        }
    }

    private func articleRow(_ article: ArticleCard) -> some View {
        let isSelected = model.isBulkSelecting
            ? model.bulkSelection.contains(article.id)
            : selection == article.id

        let hasSummary = article.aiSummary?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .isEmpty == false

        return Button {
            if model.isBulkSelecting {
                model.toggleBulkSelection(article.id)
            } else {
                selection = article.id
            }
        } label: {
            HStack(alignment: .top, spacing: 11) {
                rowCover(article)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .center, spacing: 6) {
                        if showsUnreadDot(article) {
                            Circle()
                                .fill(palette.accentGold)
                                .frame(width: 6, height: 6)
                                .shadow(color: palette.accentGold.opacity(0.65), radius: 3)
                                .accessibilityLabel("未读")
                        }

                        Text(article.title ?? "未命名文章")
                            .qiankunjieFont(.listTitle)
                            .foregroundStyle(palette.inkPrimary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }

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

                    rowMetaLine(article)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(
                minHeight: layoutMetrics.rowMinHeight(hasSummary: hasSummary),
                alignment: .center
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .background {
            RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                .fill(isSelected ? palette.elevatedSurface : Color.clear)
        }
        .overlay {
            if isSelected {
                selectedRowChrome(cornerRadius: QiankunjieRadius.control)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous))
    }

    @ViewBuilder
    private func selectedRowChrome(cornerRadius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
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

    private func rowMetaLine(_ article: ArticleCard) -> some View {
        HStack(spacing: 8) {
            if model.isSearching {
                Label(
                    article.searchSectionNames,
                    systemImage: "square.stack.3d.up"
                )
            }

            ArticleSourceLabel(source: article.source)

            if let time = displayTime(article) {
                Label(time, systemImage: "clock")
            }

            if article.isArchived,
               let category = article.category?.name ?? article.aiCategory,
               !category.isEmpty {
                Text(category)
            }

            DeepAnalysisRowBadge(summary: article.deepAnalysis)
        }
        .qiankunjieFont(.metaCaption)
        .foregroundStyle(palette.inkMuted)
        .lineLimit(1)
    }

    private func showsUnreadDot(_ article: ArticleCard) -> Bool {
        !model.isBulkSelecting
            && model.view == .inbox
            && !readingActivity.isRead(article.id)
    }

    private func articleCard(_ article: ArticleCard) -> some View {
        let isSelected = model.isBulkSelecting
            ? model.bulkSelection.contains(article.id)
            : selection == article.id

        return Button {
            if model.isBulkSelecting {
                model.toggleBulkSelection(article.id)
            } else {
                selection = article.id
            }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                cardCover(article)

                VStack(alignment: .leading, spacing: 8) {
                    rowMetaLine(article)

                    HStack(alignment: .center, spacing: 6) {
                        if showsUnreadDot(article) {
                            Circle()
                                .fill(palette.accentGold)
                                .frame(width: 6, height: 6)
                                .shadow(color: palette.accentGold.opacity(0.65), radius: 3)
                                .accessibilityLabel("未读")
                        }

                        Text(article.title ?? "未命名文章")
                            .qiankunjieFont(.listTitle)
                            .foregroundStyle(palette.inkPrimary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }

                    if let summary = article.aiSummary, !summary.isEmpty {
                        Text(summary)
                            .qiankunjieFont(.excerpt)
                            .foregroundStyle(palette.inkSecondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }

                    tags(article)
                }
                .padding(14)
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .background {
            RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous)
                .fill(isSelected ? palette.elevatedSurface : Color.clear)
        }
        .overlay {
            if isSelected {
                selectedRowChrome(cornerRadius: QiankunjieRadius.card)
            }
            if model.isBulkSelecting {
                bulkSelectionIndicator(article)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(10)
            }
        }
    }

    private func bulkSelectionIndicator(_ article: ArticleCard) -> some View {
        let isSelected = model.bulkSelection.contains(article.id)

        return Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
            .font(.system(size: 20, weight: .medium))
            .foregroundStyle(
                isSelected
                    ? palette.accentGold
                    : palette.inkMuted
            )
    }

    private func cover(_ article: ArticleCard) -> some View {
        coverImage(article)
            .frame(
                width: layoutMetrics.rowCoverSize,
                height: layoutMetrics.rowCoverSize
            )
            .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous))
            .accessibilityLabel("文章封面")
    }

    private func rowCover(_ article: ArticleCard) -> some View {
        coverImage(article)
            .frame(
                width: layoutMetrics.rowCoverSize,
                height: layoutMetrics.rowCoverSize
            )
            .clipped()
            .clipShape(
                RoundedRectangle(
                    cornerRadius: layoutMetrics.rowCoverCornerRadius,
                    style: .continuous
                )
            )
            .overlay(alignment: .topLeading) {
                if model.isBulkSelecting {
                    bulkSelectionIndicator(article)
                        .padding(6)
                }
            }
            .accessibilityLabel("文章封面")
    }

    private func cardCover(_ article: ArticleCard) -> some View {
        Color.clear
            .aspectRatio(layoutMetrics.cardCoverAspectRatio, contentMode: .fit)
            .overlay {
                coverImage(article)
            }
            .clipped()
            .clipShape(
                // 卡片上方两个角要和下方的面板圆角保持一致，否则封面会把圆角盖成直角。
                UnevenRoundedRectangle(
                    topLeadingRadius: QiankunjieRadius.card,
                    bottomLeadingRadius: 0,
                    bottomTrailingRadius: 0,
                    topTrailingRadius: QiankunjieRadius.card,
                    style: .continuous
                )
            )
            .accessibilityLabel("文章封面")
    }

    private func coverImage(_ article: ArticleCard) -> some View {
        ZStack {
            if
                let coverText = article.coverImage,
                let url = URL(string: coverText)
            {
                ArticleCoverImageView(url: url) {
                    fallbackCover(article)
                }
            } else {
                fallbackCover(article)
            }
    }
}

@MainActor
final class ArticleCoverImageCache {
    static let shared = ArticleCoverImageCache()

    private let cache = NSCache<NSURL, NSImage>()
    private var loadingTasks: [URL: Task<NSImage?, Never>] = [:]

    private init() {
        cache.countLimit = 400
    }

    func storedImage(for url: URL) -> NSImage? {
        cache.object(forKey: url as NSURL)
    }

    func prefetch(_ urls: [URL]) {
        for url in urls where storedImage(for: url) == nil {
            Task {
                await image(for: url)
            }
        }
    }

    func image(for url: URL) async -> NSImage? {
        if let cachedImage = storedImage(for: url) {
            return cachedImage
        }

        if let loadingTask = loadingTasks[url] {
            return await loadingTask.value
        }

        let loadingTask = Task {
            let image = await load(url)
            loadingTasks.removeValue(forKey: url)
            return image
        }
        loadingTasks[url] = loadingTask

        return await loadingTask.value
    }

    private func load(_ url: URL) async -> NSImage? {
        if let cachedImage = storedImage(for: url) {
            return cachedImage
        }

        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard
                let httpResponse = response as? HTTPURLResponse,
                200..<300 ~= httpResponse.statusCode,
                let image = NSImage(data: data)
            else {
                return nil
            }

            cache.setObject(image, forKey: url as NSURL)
            return image
        } catch {
            if !Task.isCancelled {
                print("Article cover load failed:", error.localizedDescription)
            }
            return nil
        }
    }
}

private struct ArticleCoverImageView<Fallback: View>: View {
    let url: URL
    @ViewBuilder let fallback: () -> Fallback

    @State private var image: NSImage?
    @State private var didFail = false

    var body: some View {
        Group {
            if let cachedImage = ArticleCoverImageCache.shared.storedImage(for: url) {
                imageView(cachedImage)
            } else if let image {
                imageView(image)
            } else {
                fallback()
            }
        }
        .task(id: url) {
            if ArticleCoverImageCache.shared.storedImage(for: url) != nil {
                return
            }

            let loadedImage = await ArticleCoverImageCache.shared.image(for: url)
            if !Task.isCancelled, let loadedImage {
                image = loadedImage
            } else if !Task.isCancelled {
                didFail = true
            }
        }
    }

    private func imageView(_ image: NSImage) -> some View {
        Image(nsImage: image)
            .resizable()
            .scaledToFill()
    }
}

    private func fallbackCover(_ article: ArticleCard) -> some View {
        ZStack {
            RoundedRectangle(
                cornerRadius: layoutMetrics.rowCoverCornerRadius,
                style: .continuous
            )
            .fill(palette.subtleFill)
            .overlay {
                RoundedRectangle(
                    cornerRadius: layoutMetrics.rowCoverCornerRadius,
                    style: .continuous
                )
                .strokeBorder(palette.hairline)
            }
            BrandAssetName.qiankunjieMark.image
                .resizable()
                .renderingMode(.template)
                .aspectRatio(contentMode: .fit)
                .padding(layoutMetrics.rowCoverSize * 0.22)
                .opacity(0.55)
                .foregroundStyle(palette.accentGold.opacity(0.72))
        }
    }

    @ViewBuilder
    private func tags(_ article: ArticleCard) -> some View {
        let tags = layoutMetrics.visibleTags(article.aiTags)

        if !tags.isEmpty {
            Text(tags.map(\.text).joined(separator: " · "))
                .qiankunjieFont(.metaCaption)
                .foregroundStyle(palette.inkMuted)
                .lineLimit(1)
        }
    }

    private var loadingView: some View {
        VStack(spacing: 10) {
            ProgressView()
            Text("正在加载文章")
                .qiankunjieFont(.uiBody)
                .foregroundStyle(palette.inkMuted)
        }
    }

    private var emptyView: some View {
        VStack(spacing: 12) {
            let asset = colorScheme == .dark
                ? BrandAssetName.emptyLibraryDark
                : BrandAssetName.emptyLibraryLight

            asset.image
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 96, height: 96)
            Text(model.view == .archive ? "归档资料库为空" : "资料库为空")
                .qiankunjieFont(.listTitle)
                .foregroundStyle(palette.inkPrimary)
            if model.view == .archive, model.appliedSearchText.isEmpty {
                Text("归档后的文章会被整理到这里，并可按分类浏览；随时可以移回收件箱。")
                    .qiankunjieFont(.uiBody)
                    .foregroundStyle(palette.inkSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 360)
            }
        }
    }

    private var errorView: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.title2)
                .foregroundStyle(palette.semanticError)
            Text(model.errorMessage ?? "加载资料库失败")
                .qiankunjieFont(.uiBody)
                .foregroundStyle(palette.inkPrimary)
                .multilineTextAlignment(.center)
            Button {
                Task {
                    await model.retry()
                }
            } label: {
                Label("重试", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(24)
    }

    private func contextSelectedCount(for request: ContextBulkActionRequest) -> Int {
        request.targetArticleID == nil ? model.bulkSelection.count : 1
    }

    private func saveLastUsedSelection(_ draft: ObsidianExportDraft) {
        guard
            let vaultURL = draft.vaultURL,
            let directoryURL = draft.directoryURL
        else {
            return
        }

        let store = ObsidianExportSettingsStore()
        store.save(
            ObsidianExportSettings(
                directoryURL: directoryURL,
                conflictPolicy: store.load().conflictPolicy
            ),
            vaultURL: vaultURL
        )
    }

    private func displayTime(_ article: ArticleCard) -> String? {
        article.publishTime?.formatted(.relative(presentation: .named))
            ?? article.createdAt?.formatted(.relative(presentation: .named))
    }

    static func sourceSystemImage(_ source: String?) -> String {
        isWeChatSource(source) ? "message" : "doc.text"
    }

    static func isWeChatSource(_ source: String?) -> Bool {
        // 覆盖「微信」转发导入与「微信公众号」网页采集两类来源。
        source?.contains("微信") == true
    }
}

struct ArticleSourceLabel: View {
    let source: String?
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        HStack(spacing: 4) {
            if CompactArticleListView.isWeChatSource(source) {
                BrandAssetName.wechatSource.image
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 12, height: 12)
                    .accessibilityLabel("微信")
            } else {
                Image(systemName: "doc.text")
            }
            Text(source ?? "未知来源")
                .foregroundStyle(palette.inkMuted)
        }
    }
}

struct DeepAnalysisRowBadge: View {
    let summary: DeepAnalysisSummary?
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        if let summary {
            switch summary.status {
            case "queued", "running":
                HStack(spacing: 3) {
                    ProgressView()
                        .controlSize(.mini)
                    Text("解析中")
                }
            case "failed":
                Label("解析失败", systemImage: "exclamationmark.circle")
                    .foregroundStyle(palette.semanticError)
            case "succeeded":
                Text("✦ 已解析")
                    .foregroundStyle(palette.accentGold)
            default:
                EmptyView()
            }
        }
    }
}
