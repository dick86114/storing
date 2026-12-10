import QiankunjieCore
import QiankunjieDesignSystem
import QiankunjieLibrary
import SwiftUI

enum LibraryCategoryMenuState: Equatable, Sendable {
    case loading
    case empty
    case failure
    case ready

    var message: String? {
        switch self {
        case .loading: "正在加载分类…"
        case .empty: "暂无启用分类"
        case .failure: "分类加载失败，重新加载"
        case .ready: nil
        }
    }
}

enum LibraryCategoryMenuPolicy {
    static func state(
        isLoading: Bool,
        errorMessage: String?,
        activeCategoryCount: Int
    ) -> LibraryCategoryMenuState {
        if isLoading {
            return .loading
        }
        if activeCategoryCount > 0 {
            return .ready
        }
        if errorMessage != nil {
            return .failure
        }
        return .empty
    }
}

struct LibraryToolbar: View {
    @Bindable var model: LibraryModel
    @Bindable var categoryCatalog: CategoryCatalogModel
    let selectedCategoryID: Int?
    let onSelectCategory: (Int?) -> Void
    @Binding var presentationMode: ArticleListPresentationMode
    var title: String = "收件箱"
    var displayedCount: Int? = nil
    var showsTrafficLightClearance: Bool = false
    var onShowSidebar: (() -> Void)? = nil
    var onSearch: () -> Void = {}
    /// 复制当前批量选择里所有文章的原文链接。
    var onCopyOriginalLinks: () -> Void = {}
    @Environment(\.qiankunjiePalette) private var palette
    @State private var isRefreshButtonHovered = false
    @State private var isSearchButtonHovered = false
    @State private var pendingBulkAction: BulkToolbarAction?
    @State private var bulkCategoryRequest: BulkCategoryRequest?
    @State private var isBulkObsidianSheetPresented = false

    var body: some View {
        Group {
            if model.isSearching {
                searchResultsHeader
                    .frame(height: 48)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    header
                        .frame(height: 48)
                    if model.isSourceFilterAvailable,
                       model.availableSources.isEmpty,
                       let message = model.sourceErrorMessage {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle")
                            Text(message)
                                .lineLimit(1)
                        }
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(palette.semanticError)
                        .padding(.bottom, 8)
                    }
                }
            }
        }
        .padding(.leading, showsTrafficLightClearance ? 78 : 12)
        .padding(.trailing, 12)
        .frame(minHeight: 48)
        .background {
            // 列表表头不再使用 MainWindowDragArea / WindowDragGesture：
            // 拖拽层会与搜索、筛选按钮争夺命中测试，导致点击无响应。
            palette.listBackground
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(palette.hairline)
                .frame(height: 1)
        }
        .confirmationDialog(
            pendingBulkConfirmation?.title ?? "确认批量操作",
            isPresented: isBulkActionDialogPresented,
            presenting: pendingBulkAction
        ) { action in
            Button(
                BulkToolbarPolicy.confirmation(for: action, selectedCount: model.bulkSelection.count).confirmTitle,
                role: BulkToolbarPolicy.confirmation(for: action, selectedCount: model.bulkSelection.count).isDestructive ? .destructive : nil
            ) {
                if action == .bulkObsidian {
                    pendingBulkAction = nil
                    isBulkObsidianSheetPresented = true
                } else {
                    runBulkToolbarAction(action)
                }
            }
            Button("取消", role: .cancel) {}
        } message: { _ in
            Text(pendingBulkConfirmation?.message ?? "")
        }
        .sheet(item: $bulkCategoryRequest) { request in
            BulkCategorySelectionSheet(
                model: model,
                catalog: categoryCatalog,
                request: request
            )
        }
        .sheet(isPresented: $isBulkObsidianSheetPresented) {
            ObsidianExportSheet(
                initialDraft: .lastUsed(
                    articleTitle: "批量导出",
                    settingsStore: ObsidianExportSettingsStore()
                ),
                onCancel: {
                    isBulkObsidianSheetPresented = false
                },
                onConfirm: { draft in
                    isBulkObsidianSheetPresented = false
                    saveLastUsedSelection(draft)
                    runBulkToolbarAction(
                        .bulkObsidian,
                        obsidianDestination: draft.directoryURL
                    )
                },
                showsTitle: false,
                subtitle: "已选 \(model.bulkSelection.count) 篇文章"
            )
        }
    }

    private var searchResultsHeader: some View {
        HStack(spacing: 10) {
            if let onShowSidebar {
                sidebarRevealButton(onShowSidebar)
            }

            Image(systemName: "magnifyingglass")
                .foregroundStyle(palette.accentGold)

            VStack(alignment: .leading, spacing: 2) {
                Text("搜索结果")
                    .qiankunjieFont(.listTitle)
                    .foregroundStyle(palette.inkPrimary)

                Text("“\(model.appliedSearchText)” · 全部资料库")
                    .qiankunjieFont(.metaCaption)
                    .foregroundStyle(palette.inkMuted)
                    .lineLimit(1)
            }

            Spacer(minLength: 12)

            if model.isLoading || model.isRefreshing {
                ProgressView()
                    .controlSize(.small)
            }

            Button {
                model.clearSearch()
                reload()
            } label: {
                Label("清除", systemImage: "xmark.circle.fill")
                    .font(.system(size: 12, weight: .medium))
            }
            .buttonStyle(QiankunjiePlainButtonStyle())
            .help("清除搜索")
        }
    }

    private var isBulkActionDialogPresented: Binding<Bool> {
        Binding(
            get: { pendingBulkAction != nil },
            set: { isPresented in
                if !isPresented {
                    pendingBulkAction = nil
                }
            }
        )
    }

    private var header: some View {
        HStack(spacing: 8) {
            if let onShowSidebar {
                sidebarRevealButton(onShowSidebar)
            }

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(title)
                    .qiankunjieFont(.listTitle)
                    .foregroundStyle(palette.inkPrimary)

                Text(countText)
                    .qiankunjieFont(.metaCaption)
                    .foregroundStyle(palette.inkMuted)
                    .monospacedDigit()

                if model.isShowingCache {
                    Image(systemName: "wifi.slash")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(palette.inkMuted)
                        .help("离线缓存")
                }
            }
            .lineLimit(1)
            .layoutPriority(1)

            Spacer(minLength: 8)

            if model.isBulkSelecting {
                bulkControls
            } else {
                searchCapsule
                sortMenu
            }
        }
    }

    private func sidebarRevealButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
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

    private var countText: String {
        if let displayedCount {
            return "共 \(displayedCount) 篇"
        }
        if let count = model.count(for: model.view) {
            return "共 \(count) 篇"
        }
        return "共 \(model.total) 篇"
    }

    private var searchCapsule: some View {
        Button(action: onSearch) {
            HStack(spacing: 5) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11, weight: .medium))
                Text("搜索")
                    .font(.system(size: 11.5, weight: .medium))
                Text("⌘K")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(palette.inkMuted)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(palette.subtleFill, in: RoundedRectangle(cornerRadius: QiankunjieRadius.control))
            }
            .foregroundStyle(isSearchButtonHovered ? palette.accentGold : palette.inkSecondary)
            .padding(.horizontal, 8)
            .frame(height: 26)
            .background {
                RoundedRectangle(cornerRadius: QiankunjieRadius.control)
                    .fill(isSearchButtonHovered ? palette.accentSoftPill : palette.subtleFill)
            }
            .overlay {
                RoundedRectangle(cornerRadius: QiankunjieRadius.control)
                    .strokeBorder(
                        isSearchButtonHovered ? palette.accentBorder : palette.hairline
                    )
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .onHover { hovering in
            isSearchButtonHovered = hovering
        }
        .animation(.easeOut(duration: 0.16), value: isSearchButtonHovered)
        .help("搜索资料库（⌘K）")
        .accessibilityLabel("搜索资料库")
    }

    private var sortMenu: some View {
        Menu {
            Section("排序") {
                ForEach(model.availableSorts, id: \.self) { sort in
                    Button {
                        model.selectSort(sort)
                        reload()
                    } label: {
                        if model.sort == sort {
                            Label(sort.title, systemImage: "checkmark")
                        } else {
                            Text(sort.title)
                        }
                    }
                }
                Button {
                    model.toggleOrder()
                    reload()
                } label: {
                    Label(
                        model.order == .asc ? "改为降序" : "改为升序",
                        systemImage: model.order == .asc ? "arrow.down" : "arrow.up"
                    )
                }
            }

            Divider()

            if model.isSourceFilterAvailable {
                Menu("来源：\(model.source ?? "全部")") {
                    Button("全部来源") {
                        model.selectSource(nil)
                        reload()
                    }
                    ForEach(model.availableSources) { source in
                        Button("\(source.source)（\(source.count)）") {
                            model.selectSource(source.source)
                            reload()
                        }
                    }
                }

                // 归档页的左侧栏已经提供完整分类树，中栏不再重复。
                if model.view != .archive {
                    Menu("分类：\(selectedCategoryName)") {
                        Button("全部文章") {
                            onSelectCategory(nil)
                        }
                        ForEach(categoryCatalog.activeCategories) { category in
                            Button("\(category.name)（\(categoryCatalog.count(for: category.id))）") {
                                onSelectCategory(category.id)
                            }
                        }
                    }
                }
            }

            Divider()

            Menu("列表样式") {
                ForEach(ArticleListPresentationMode.allCases) { mode in
                    Button {
                        presentationMode = mode
                    } label: {
                        if presentationMode == mode {
                            Label(mode.title, systemImage: "checkmark")
                        } else {
                            Text(mode.title)
                        }
                    }
                }
            }

            Button {
                guard !model.isRefreshing else { return }
                reload(reset: false)
            } label: {
                Label("刷新", systemImage: "arrow.clockwise")
            }
            .disabled(model.isRefreshing)

            Button {
                model.toggleBulkMode()
            } label: {
                Label("批量操作", systemImage: "checklist")
            }
            .disabled(model.articles.isEmpty)
        } label: {
            // 悬停状态留在独立的标签子视图里，避免菜单打开期间重算 Menu 内容。
            SortMenuLabel(isRefreshing: model.isRefreshing)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .help("排序与筛选")
        .accessibilityLabel("排序与筛选")
    }

    private var controlSurface: some View {
        RoundedRectangle(cornerRadius: QiankunjieRadius.control)
            .fill(palette.elevatedSurface)
            .overlay {
                RoundedRectangle(cornerRadius: QiankunjieRadius.control)
                    .strokeBorder(palette.hairline)
            }
    }

    private var presentationModeButton: some View {
        HStack(spacing: 2) {
            ForEach(ArticleListPresentationMode.allCases) { mode in
                presentationModeSelectionButton(mode)
            }
        }
        .background { controlSurface }
        .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.control))
        .help("切换文章列表样式")
    }

    private func presentationModeSelectionButton(_ mode: ArticleListPresentationMode) -> some View {
        let isSelected = presentationMode == mode

        return Button {
            presentationMode = mode
        } label: {
            Image(systemName: mode.systemImage)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(
                    isSelected
                        ? palette.accentGold
                        : palette.inkMuted
                )
                .frame(width: 27, height: 24)
                .background {
                    RoundedRectangle(cornerRadius: QiankunjieRadius.control)
                        .fill(isSelected ? palette.accentSoftPill : .clear)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .accessibilityLabel("\(mode.title)样式")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .help("切换到\(mode.title)样式")
    }

    private var sortPicker: some View {
        Menu {
            ForEach(model.availableSorts, id: \.self) { sort in
                Button(sort.title) {
                    model.selectSort(sort)
                    reload()
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.system(size: 11, weight: .medium))
                Text(model.sort.title)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(palette.inkSecondary)
            .frame(width: 104, height: 28)
            .padding(.horizontal, 7)
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .menuIndicator(.visible)
        .buttonStyle(QiankunjiePlainButtonStyle())
        .disabled(!model.appliedSearchText.isEmpty)
        .background { controlSurface }
        .help("选择排序")
    }

    private var orderButton: some View {
        Button {
            model.toggleOrder()
            reload()
        } label: {
            Image(systemName: model.order == .asc ? "arrow.up" : "arrow.down")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.inkSecondary)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .disabled(!model.appliedSearchText.isEmpty)
        .background { controlSurface }
        .help(model.order == .asc ? "当前升序" : "当前降序")
    }

    private var sourcePicker: some View {
        Menu {
            Button("全部来源") {
                model.selectSource(nil)
                reload()
            }
            ForEach(model.availableSources) { source in
                Button("\(source.source)（\(source.count)）") {
                    model.selectSource(source.source)
                    reload()
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "tray.full")
                    .font(.system(size: 11, weight: .medium))
                Text(model.source ?? "全部来源")
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(palette.inkSecondary)
            .frame(maxWidth: 128, alignment: .leading)
            .frame(height: 28)
            .padding(.horizontal, 7)
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .menuIndicator(.visible)
        .buttonStyle(QiankunjiePlainButtonStyle())
        .background { controlSurface }
        .help("选择来源")
    }

    private var categoryPicker: some View {
        Menu {
            Button("全部文章") {
                onSelectCategory(nil)
            }

            Divider()

            switch categoryMenuState {
            case .loading, .empty:
                Button(categoryMenuState.message ?? "") {}
                    .disabled(true)
            case .failure:
                Button("分类加载失败，重新加载") {
                    Task {
                        await categoryCatalog.load()
                    }
                }
            case .ready:
                ForEach(categoryCatalog.activeCategories) { category in
                    Button("\(category.name)（\(categoryCatalog.count(for: category.id))）") {
                        onSelectCategory(category.id)
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "folder")
                    .font(.system(size: 11, weight: .medium))
                Text(selectedCategoryName)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(palette.inkSecondary)
            .frame(maxWidth: 128, alignment: .leading)
            .frame(height: 28)
            .padding(.horizontal, 7)
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .menuIndicator(.visible)
        .buttonStyle(QiankunjiePlainButtonStyle())
        .background { controlSurface }
        .help("选择分类")
    }

    private var categoryMenuState: LibraryCategoryMenuState {
        LibraryCategoryMenuPolicy.state(
            isLoading: categoryCatalog.isLoading,
            errorMessage: categoryCatalog.errorMessage,
            activeCategoryCount: categoryCatalog.activeCategories.count
        )
    }

    private var selectedCategoryName: String {
        guard let selectedCategoryID,
              let category = categoryCatalog.activeCategories.first(where: {
                  $0.id == selectedCategoryID
              })
        else {
            return "全部文章"
        }
        return category.name
    }

    private var refreshButton: some View {
        Button {
            guard !model.isRefreshing else { return }

            reload(reset: false)
        } label: {
            ZStack {
                if model.isRefreshing {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(
                            isRefreshButtonHovered
                                ? palette.accentGold
                                : palette.inkMuted
                        )
                }
            }
            .frame(width: 28, height: 28)
            .background {
                if isRefreshButtonHovered {
                    RoundedRectangle(cornerRadius: QiankunjieRadius.control)
                        .fill(palette.accentSoftPill)
                } else {
                    controlSurface
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .disabled(model.isRefreshing)
        .onHover { isHovered in
            guard isHovered != isRefreshButtonHovered else { return }

            isRefreshButtonHovered = isHovered
        }
        .animation(.easeOut(duration: 0.16), value: isRefreshButtonHovered)
        .help("刷新资料库")
    }

    private var bulkEntryButton: some View {
        Button {
            model.toggleBulkMode()
        } label: {
            bulkButtonLabel("批量操作", systemImage: "checklist")
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .disabled(model.articles.isEmpty)
        .help("进入批量操作")
    }

    private var bulkControls: some View {
        HStack(spacing: 8) {
            Text("已选 \(model.bulkSelection.count) 篇")
                .qiankunjieFont(.metaCaption)
                .foregroundStyle(palette.inkMuted)

            Button {
                model.selectAllLoadedForBulk()
            } label: {
                Text("全选")
                    .qiankunjieFont(.metaCaption)
                    .foregroundStyle(palette.inkSecondary)
                    .padding(.horizontal, 9)
                    .frame(height: 28)
            }
            .buttonStyle(QiankunjiePlainButtonStyle())
            .disabled(model.articles.isEmpty || model.bulkRunningAction != nil)
            .background { controlSurface }

            Button {
                model.invertBulkSelection()
            } label: {
                Text("反选")
                    .qiankunjieFont(.metaCaption)
                    .foregroundStyle(palette.inkSecondary)
                    .padding(.horizontal, 9)
                    .frame(height: 28)
            }
            .buttonStyle(QiankunjiePlainButtonStyle())
            .disabled(model.articles.isEmpty || model.bulkRunningAction != nil)
            .background { controlSurface }

            bulkActionMenu

            exitBulkButton
        }
    }

    private var bulkActionMenu: some View {
        Menu {
            Button("复制选中文章原文链接") {
                onCopyOriginalLinks()
            }
            .disabled(model.bulkSelection.isEmpty)

            Divider()

            ForEach(BulkArticlePolicy.actionGroups(for: model.view), id: \.self) { group in
                if group != BulkArticlePolicy.actionGroups(for: model.view).first {
                    Divider()
                }

                ForEach(
                    BulkArticlePolicy.actions(
                        in: group,
                        for: selectedArticles(),
                        view: model.view
                    ),
                    id: \.self
                ) { action in
                    Button(actionTitle(action)) {
                        switch action {
                        case .archive:
                            bulkCategoryRequest = BulkCategoryRequest(purpose: .archive, targetArticleID: nil)
                        case .setCategory:
                            bulkCategoryRequest = BulkCategoryRequest(purpose: .setCategory, targetArticleID: nil)
                        default:
                            pendingBulkAction = action
                        }
                    }
                }
            }
        } label: {
            bulkButtonLabel("批量操作", systemImage: "chevron.up.chevron.down")
        }
        .menuStyle(.button)
        .menuIndicator(.visible)
        .buttonStyle(QiankunjiePlainButtonStyle())
        .disabled(model.bulkSelection.isEmpty || model.bulkRunningAction != nil)
        .help("选择批量操作")
    }

    private func selectedArticles() -> [ArticleCard] {
        model.articles.filter { model.bulkSelection.contains($0.id) }
    }

    private var exitBulkButton: some View {
        Button {
            model.toggleBulkMode()
        } label: {
            bulkButtonLabel("退出", systemImage: "xmark")
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .disabled(!BulkToolbarPolicy.canExit(bulkRunningAction: model.bulkRunningAction))
        .help("退出批量操作")
    }

    private func bulkButtonLabel(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .medium))
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
        }
        .foregroundStyle(palette.inkSecondary)
        .padding(.horizontal, 9)
        .frame(height: 28)
        .background(
            RoundedRectangle(cornerRadius: QiankunjieRadius.control)
                .fill(palette.subtleFill)
        )
    }

    private var pendingBulkConfirmation: BulkConfirmationCopy? {
        pendingBulkAction.map {
            BulkToolbarPolicy.confirmation(for: $0, selectedCount: model.bulkSelection.count)
        }
    }

    private func actionTitle(_ action: BulkToolbarAction) -> String {
        BulkToolbarPolicy.menuTitle(for: action)
    }

    private func runBulkToolbarAction(
        _ action: BulkToolbarAction,
        obsidianDestination: URL? = nil
    ) {
        pendingBulkAction = nil
        Task {
            await model.runBulkToolbarAction(
                action,
                obsidianDestination: obsidianDestination
            )
        }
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

    private func reload(reset: Bool = true) {
        Task {
            await model.load(reset: reset)
        }
    }
}

/// 排序与筛选菜单的独立标签：悬停态只影响本视图，
/// 不会在 NSMenu 跟踪期间驱动 Menu 内容重建。
private struct SortMenuLabel: View {
    let isRefreshing: Bool
    @State private var isSortMenuHovered = false
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        ZStack {
            if isRefreshing {
                ProgressView()
                    .controlSize(.mini)
            } else {
                Image(systemName: "line.3.horizontal.decrease")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(
                        isSortMenuHovered ? palette.accentGold : palette.inkSecondary
                    )
            }
        }
        .frame(width: 28, height: 26)
        .background {
            RoundedRectangle(cornerRadius: QiankunjieRadius.control)
                .fill(isSortMenuHovered ? palette.accentSoftPill : palette.elevatedSurface)
        }
        .overlay {
            RoundedRectangle(cornerRadius: QiankunjieRadius.control)
                .strokeBorder(isSortMenuHovered ? palette.accentBorder : palette.hairline)
        }
        .contentShape(Rectangle())
        .onHover { hovering in
            guard let next = MenuHoverPolicy.nextState(
                current: isSortMenuHovered,
                incoming: hovering
            ) else { return }
            isSortMenuHovered = next
        }
        .animation(.easeOut(duration: 0.16), value: isSortMenuHovered)
    }
}

extension LibraryView {
    var title: String {
        switch self {
        case .inbox: "收件箱"
        case .favorites: "收藏"
        case .archive: "归档"
        case .published: "已发布"
        }
    }
}

private extension ArticleSort {
    var title: String {
        switch self {
        case .collected: "最新收录"
        case .published: "最新发布"
        case .favorited: "最近收藏"
        case .archived: "最近归档"
        }
    }
}
