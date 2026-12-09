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

/// 列表时间字段的明确展示：优先使用发布时间，没有发布时间时回退到采集时间。
/// 文案带「发布 / 采集」前缀消除歧义，悬浮时给出完整日期。
enum ArticleListDatePresentation {
    enum Kind: Equatable, Sendable {
        case published
        case collected
    }

    struct Presentation: Equatable, Sendable {
        let kind: Kind
        let text: String
        let help: String
    }

    static func make(
        publishTime: Date?,
        createdAt: Date?,
        relativeTo now: Date = .now,
        locale: Locale = .current
    ) -> Presentation? {
        if let publishTime {
            return presentation(
                kind: .published,
                date: publishTime,
                relativeTo: now,
                locale: locale
            )
        }
        if let createdAt {
            return presentation(
                kind: .collected,
                date: createdAt,
                relativeTo: now,
                locale: locale
            )
        }
        return nil
    }

    private static func presentation(
        kind: Kind,
        date: Date,
        relativeTo now: Date,
        locale: Locale
    ) -> Presentation {
        let relative = relativeText(for: date, relativeTo: now, locale: locale)
        let full = fullText(for: date, locale: locale)

        switch kind {
        case .published:
            return Presentation(
                kind: kind,
                text: "发布 · \(relative)",
                help: "发布时间：\(full)"
            )
        case .collected:
            return Presentation(
                kind: kind,
                text: "采集 · \(relative)",
                help: "采集时间：\(full)"
            )
        }
    }

    static func relativeText(
        for date: Date,
        relativeTo now: Date,
        locale: Locale
    ) -> String {
        if abs(now.timeIntervalSince(date)) < 60 {
            return "刚刚"
        }
        return SharedFormatters.relativeText(for: date, relativeTo: now, locale: locale)
    }

    static func fullText(for date: Date, locale: Locale) -> String {
        date.formatted(
            .dateTime
                .year()
                .month()
                .day()
                .hour()
                .minute()
                .locale(locale)
        )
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
    var showsTrafficLightClearance: Bool = false
    var onShowSidebar: (() -> Void)? = nil
    var onSearch: () -> Void = {}
    @Environment(\.qiankunjiePalette) private var palette
    @Environment(\.colorScheme) private var colorScheme
    @State private var contextBulkAction: ContextBulkActionRequest?
    @State private var contextBulkCategoryRequest: BulkCategoryRequest?
    @State private var contextObsidianArticleID: Int?
    @State private var isContextObsidianSheetPresented = false
    @State private var resultToast: String?
    @State private var failedCoverArticleIDs: Set<Int> = []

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
                showsTrafficLightClearance: showsTrafficLightClearance,
                onShowSidebar: onShowSidebar,
                onSearch: onSearch,
                onCopyOriginalLinks: {
                    copyOriginalLinks(selectedArticles())
                }
            )
            content
                .statusToast(message: $resultToast)
        }
        .background(palette.listBackground)
        // 顶栏下方自带滚动边缘遮蔽，这里再裁切一次防止滚动内容渗入顶栏。
        .clipped()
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
                    Self.validCoverURL(from: article.coverImage)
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
            HStack(alignment: .top, spacing: 8) {
                if model.isBulkSelecting {
                    bulkSelectionIndicator(article)
                        .padding(.top, 2)
                } else {
                    unreadDotGutter(isUnread: showsUnreadDot(article))
                        .padding(.top, 7)
                }

                HStack(alignment: .top, spacing: 11) {
                    if hasVisibleCover(article) {
                        rowCover(article)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(article.decodedTitle ?? "未命名文章")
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
                                .lineLimit(1)
                                .multilineTextAlignment(.leading)
                        }

                        rowMetaLine(article)
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(.leading, 8)
            .padding(.trailing, 12)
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

            ArticleSourceLabel(
                source: article.source,
                originalURL: article.originalURL
            )

            if let date = ArticleListDatePresentation.make(
                publishTime: article.publishTime,
                createdAt: article.createdAt
            ) {
                Label(date.text, systemImage: "clock")
                    .help(date.help)
                    .accessibilityLabel(date.help)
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
                if hasVisibleCover(article) {
                    cardCover(article)
                }

                VStack(alignment: .leading, spacing: 8) {
                    rowMetaLine(article)

                    Text(article.decodedTitle ?? "未命名文章")
                        .qiankunjieFont(.listTitle)
                        .foregroundStyle(palette.inkPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .overlay(alignment: .topLeading) {
                            if showsUnreadDot(article) {
                                Circle()
                                    .fill(palette.accentGold)
                                    .frame(width: 6, height: 6)
                                    .shadow(color: palette.accentGold.opacity(0.65), radius: 3)
                                    .offset(x: -10, y: 7)
                                    .accessibilityLabel("未读")
                            }
                        }

                    if let summary = article.aiSummary, !summary.isEmpty {
                        Text(summary)
                            .qiankunjieFont(.excerpt)
                            .foregroundStyle(palette.inkSecondary)
                            .lineLimit(1)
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

    private func unreadDotGutter(isUnread: Bool) -> some View {
        Circle()
            .fill(palette.accentGold)
            .frame(width: 6, height: 6)
            .shadow(color: palette.accentGold.opacity(0.65), radius: 3)
            .opacity(isUnread ? 1 : 0)
            .accessibilityLabel("未读")
            .accessibilityHidden(!isUnread)
    }

    private func coverURL(for article: ArticleCard) -> URL? {
        Self.validCoverURL(from: article.coverImage)
    }

    private func hasVisibleCover(_ article: ArticleCard) -> Bool {
        guard let url = coverURL(for: article) else { return false }
        return !failedCoverArticleIDs.contains(article.id)
            && !ArticleCoverImageCache.shared.hasFailed(for: url)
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

    @ViewBuilder
    private func coverImage(_ article: ArticleCard) -> some View {
        if let url = coverURL(for: article) {
            ArticleCoverImageView(
                url: url,
                maxPixelSize: ArticleCoverImageCache.listPixelSize,
                onFail: {
                    failedCoverArticleIDs.insert(article.id)
                }
            ) {
                loadingCoverPlaceholder
            }
        }
    }

    private var loadingCoverPlaceholder: some View {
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
        ArticleListSkeletonView()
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

    static func sourceSystemImage(_ source: String?) -> String {
        isWeChatSource(source) ? "message" : "doc.text"
    }

    static func isWeChatSource(_ source: String?) -> Bool {
        // 覆盖「微信」转发导入与「微信公众号」网页采集两类来源。
        guard let source else { return false }
        return source.contains("微信") || source.localizedCaseInsensitiveContains("wechat")
    }

    static func isWeChatArticle(source: String?, originalURL: String?) -> Bool {
        if isWeChatSource(source) {
            return true
        }
        guard
            let rawURL = originalURL?.trimmingCharacters(in: .whitespacesAndNewlines),
            !rawURL.isEmpty
        else {
            return false
        }
        if let host = URL(string: rawURL)?.host?.lowercased() {
            return host == "mp.weixin.qq.com"
                || host == "weixin.qq.com"
                || host.hasSuffix(".weixin.qq.com")
        }
        return rawURL.localizedCaseInsensitiveContains("mp.weixin.qq.com")
    }

    static func validCoverURL(from raw: String?) -> URL? {
        guard
            let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
            !trimmed.isEmpty,
            let url = URL(string: trimmed),
            let scheme = url.scheme?.lowercased(),
            scheme == "http" || scheme == "https",
            url.host?.isEmpty == false
        else {
            return nil
        }
        return url
    }
}

@MainActor
final class ArticleCoverImageCache {
    static let shared = ArticleCoverImageCache()

    /// 列表小图 160px、欢迎页/详情 640px，统一走 ImageIO 后台降采样解码。
    static let listPixelSize = 160
    static let detailPixelSize = 640
    private static let failedTTL: TimeInterval = 5 * 60

    private let cache = NSCache<NSString, NSImage>()
    private var loadingTasks: [String: Task<NSImage?, Never>] = [:]
    private var failedURLs: [URL: Date] = [:]
    private let session: URLSession

    private init() {
        cache.countLimit = 400
        // 按解码后的真实像素字节计费，封顶 40MB，杜绝整页大图常驻。
        cache.totalCostLimit = 40 * 1024 * 1024
        let configuration = URLSessionConfiguration.default
        configuration.urlCache = URLCache(
            memoryCapacity: 8 * 1024 * 1024,
            diskCapacity: 150 * 1024 * 1024
        )
        session = URLSession(configuration: configuration)
    }

    func storedImage(for url: URL, maxPixelSize: Int = detailPixelSize) -> NSImage? {
        cache.object(forKey: Self.cacheKey(url, maxPixelSize: maxPixelSize) as NSString)
    }

    func hasFailed(for url: URL) -> Bool {
        guard let failedAt = failedURLs[url] else { return false }
        if Date().timeIntervalSince(failedAt) > Self.failedTTL {
            failedURLs.removeValue(forKey: url)
            return false
        }
        return true
    }

    func prefetch(_ urls: [URL], maxPixelSize: Int = listPixelSize) {
        let pending = urls.filter {
            storedImage(for: $0, maxPixelSize: maxPixelSize) == nil && !hasFailed(for: $0)
        }
        guard !pending.isEmpty else { return }
        Task {
            // 限并发 4，避免一次追加几十行时同时解压几十张封面。
            await withTaskGroup(of: Void.self) { group in
                var iterator = pending.makeIterator()
                for _ in 0..<4 {
                    guard let url = iterator.next() else { break }
                    group.addTask { [weak self] in
                        _ = await self?.image(for: url, maxPixelSize: maxPixelSize)
                    }
                }
                while await group.next() != nil {
                    guard let url = iterator.next() else { continue }
                    group.addTask { [weak self] in
                        _ = await self?.image(for: url, maxPixelSize: maxPixelSize)
                    }
                }
            }
        }
    }

    func image(for url: URL, maxPixelSize: Int = detailPixelSize) async -> NSImage? {
        let key = Self.cacheKey(url, maxPixelSize: maxPixelSize)
        if let cachedImage = cache.object(forKey: key as NSString) {
            return cachedImage
        }
        if hasFailed(for: url) {
            return nil
        }
        if let loadingTask = loadingTasks[key] {
            return await loadingTask.value
        }

        let loadingTask = Task {
            let image = await load(url, maxPixelSize: maxPixelSize)
            loadingTasks.removeValue(forKey: key)
            return image
        }
        loadingTasks[key] = loadingTask

        return await loadingTask.value
    }

    private func load(_ url: URL, maxPixelSize: Int) async -> NSImage? {
        if let cachedImage = storedImage(for: url, maxPixelSize: maxPixelSize) {
            return cachedImage
        }

        do {
            // 下载与解码都在 nonisolated 的 cooperative 线程执行，主线程不再直接解大图。
            let image = await Self.fetchAndDownsample(
                url,
                session: session,
                maxPixelSize: maxPixelSize
            )

            guard let image else {
                failedURLs[url] = Date()
                return nil
            }
            failedURLs.removeValue(forKey: url)
            let cost = Self.pixelCost(of: image)
            cache.setObject(image, forKey: Self.cacheKey(url, maxPixelSize: maxPixelSize) as NSString, cost: cost)
            return image
        } catch {
            if !Task.isCancelled {
                failedURLs[url] = Date()
                print("Article cover load failed:", error.localizedDescription)
            }
            return nil
        }
    }

    private static func cacheKey(_ url: URL, maxPixelSize: Int) -> String {
        "\(url.absoluteString)#\(maxPixelSize)"
    }

    private static func pixelCost(of image: NSImage) -> Int {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return 1
        }
        return max(1, cgImage.width * cgImage.height * 4)
    }

    nonisolated private static func fetchAndDownsample(
        _ url: URL,
        session: URLSession,
        maxPixelSize: Int
    ) async -> NSImage? {
        guard
            let (data, response) = try? await session.data(from: url),
            let httpResponse = response as? HTTPURLResponse,
            200..<300 ~= httpResponse.statusCode
        else {
            return nil
        }
        return downsample(data, maxPixelSize: maxPixelSize)
    }

    nonisolated private static func downsample(_ data: Data, maxPixelSize: Int) -> NSImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(
            source,
            0,
            options as CFDictionary
        ) else {
            return nil
        }
        return NSImage(
            cgImage: cgImage,
            size: NSSize(width: cgImage.width, height: cgImage.height)
        )
    }
}

struct ArticleCoverImageView<Fallback: View>: View {
    let url: URL
    var maxPixelSize: Int = ArticleCoverImageCache.detailPixelSize
    var onFail: (() -> Void)? = nil
    @ViewBuilder let fallback: () -> Fallback

    @State private var image: NSImage?
    @State private var didFail = false

    var body: some View {
        Group {
            if let cachedImage = ArticleCoverImageCache.shared.storedImage(
                for: url,
                maxPixelSize: maxPixelSize
            ) {
                imageView(cachedImage)
            } else if let image {
                imageView(image)
            } else if !didFail {
                fallback()
            }
        }
        .task(id: url) {
            if ArticleCoverImageCache.shared.storedImage(
                for: url,
                maxPixelSize: maxPixelSize
            ) != nil {
                return
            }
            if ArticleCoverImageCache.shared.hasFailed(for: url) {
                didFail = true
                onFail?()
                return
            }

            let loadedImage = await ArticleCoverImageCache.shared.image(
                for: url,
                maxPixelSize: maxPixelSize
            )
            if !Task.isCancelled, let loadedImage {
                image = loadedImage
            } else if !Task.isCancelled {
                didFail = true
                onFail?()
            }
        }
    }

    private func imageView(_ image: NSImage) -> some View {
        Image(nsImage: image)
            .resizable()
            .scaledToFill()
    }
}

struct ArticleSourceLabel: View {
    let source: String?
    var originalURL: String? = nil
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        HStack(spacing: 4) {
            if CompactArticleListView.isWeChatArticle(source: source, originalURL: originalURL) {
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
