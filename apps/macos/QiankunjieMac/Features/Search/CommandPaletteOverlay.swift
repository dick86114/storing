import AppKit
import QiankunjieCore
import QiankunjieDesignSystem
import QiankunjieLibrary
import SwiftUI

struct CommandPaletteCommand: Identifiable {
    let id: String
    let title: String
    let subtitle: String?
    let systemImage: String
    let shortcut: String?
    let action: @MainActor () -> Void
}

/// ⌘K 命令与搜索浮窗：整合资料库搜索和全局快捷指令。
struct CommandPaletteOverlay: View {
    @Bindable var searchModel: LibraryModel
    let commands: [CommandPaletteCommand]
    var initialQuery = ""
    let onSelectArticle: (ArticleCard) -> Void
    let onClose: () -> Void
    @State private var query: String
    @State private var selectedIndex = 0
    @State private var keyMonitor: Any?
    @FocusState private var isSearchFocused: Bool
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.qiankunjiePalette) private var palette

    init(
        searchModel: LibraryModel,
        commands: [CommandPaletteCommand],
        initialQuery: String = "",
        onSelectArticle: @escaping (ArticleCard) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.searchModel = searchModel
        self.commands = commands
        self.initialQuery = initialQuery
        self.onSelectArticle = onSelectArticle
        self.onClose = onClose
        _query = State(initialValue: initialQuery)
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var articles: [ArticleCard] {
        guard !trimmedQuery.isEmpty else { return [] }
        return Array(searchModel.articles.prefix(5))
    }

    private var visibleCommands: [CommandPaletteCommand] {
        guard !trimmedQuery.isEmpty else { return commands }
        let matched = commands.filter {
            $0.title.localizedCaseInsensitiveContains(trimmedQuery)
                || ($0.subtitle?.localizedCaseInsensitiveContains(trimmedQuery) ?? false)
        }
        // 搜索文章时仍保留快捷指令区，避免浮窗只剩空白。
        return matched.isEmpty ? commands : matched
    }

    private var itemCount: Int {
        articles.count + visibleCommands.count
    }

    private var cardHeight: CGFloat {
        let articleSection = trimmedQuery.isEmpty
            ? 0
            : CGFloat(articles.count) * 36 + 30
        let commandSection = CGFloat(visibleCommands.count) * 34 + 30
        return min(520, 130 + articleSection + commandSection)
    }

    var body: some View {
        ZStack {
            // 毛玻璃背景：材质负责模糊同一窗口内的内容，叠一层暗色保证浮窗层级。
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture(perform: close)

            Rectangle()
                .fill(Color.black.opacity(colorScheme == .dark ? 0.32 : 0.14))
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture(perform: close)

            card
                .frame(width: 580, height: cardHeight)
                .transition(.opacity.combined(with: .scale(scale: 0.985, anchor: .center)))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onExitCommand(perform: close)
        .focusable()
        .onKeyPress(.downArrow) {
            moveSelection(1)
            return .handled
        }
        .onKeyPress(.upArrow) {
            moveSelection(-1)
            return .handled
        }
        .task {
            isSearchFocused = true
            if trimmedQuery.isEmpty {
                searchModel.clearSearch()
            }
            installKeyMonitor()
        }
        .onDisappear {
            removeKeyMonitor()
        }
        .task(id: query) {
            await updateSearch()
        }
        .onChange(of: searchModel.articles.count) {
            clampSelection()
        }
    }

    private var card: some View {
        GlassSurface(role: .chrome, cornerRadius: QiankunjieRadius.sheet, showsBorder: false) {
            VStack(spacing: 0) {
                searchHeader
                Rectangle()
                    .fill(palette.hairline)
                    .frame(height: 1)

                results
                    .frame(maxHeight: 430)

                footer
            }
        }
        .overlay(alignment: .top) {
            LinearGradient(
                colors: [.clear, palette.goldShimmer, .clear],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(height: 1)
            .padding(.horizontal, 22)
        }
    }

    private var searchHeader: some View {
        HStack(spacing: 11) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(palette.accentGold)

            TextField("搜索文章，或输入指令…", text: $query)
                .textFieldStyle(.plain)
                .qiankunjieFont(.sectionTitle)
                .foregroundStyle(palette.inkPrimary)
                .focused($isSearchFocused)
                .onSubmit(activateSelection)

            if searchModel.isLoading, !trimmedQuery.isEmpty {
                ProgressView()
                    .controlSize(.small)
            }

            Text("esc")
                .qiankunjieFont(.metaCaption)
                .monospaced()
                .foregroundStyle(palette.inkMuted)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(palette.subtleFill, in: Capsule())
        }
        .padding(.horizontal, 18)
        .frame(height: 58)
    }

    @ViewBuilder
    private var results: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 3) {
                    if !trimmedQuery.isEmpty {
                        sectionTitle("匹配文章")
                        articleRows
                    }

                    if !visibleCommands.isEmpty {
                        sectionTitle("快捷指令")
                            .padding(.top, trimmedQuery.isEmpty ? 0 : 6)

                        ForEach(Array(visibleCommands.enumerated()), id: \.element.id) { offset, command in
                            commandRow(command, index: articles.count + offset)
                                .id(command.id)
                        }
                    }
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 9)
            }
            .scrollIndicators(.hidden)
            .onChange(of: selectedIndex) {
                guard let id = selectedItemID else { return }
                withAnimation(.easeOut(duration: 0.12)) {
                    proxy.scrollTo(id, anchor: .center)
                }
            }
        }
    }

    @ViewBuilder
    private var articleRows: some View {
        if searchModel.isLoading {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("正在搜索…")
                    .qiankunjieFont(.metaCaption)
                    .foregroundStyle(palette.inkMuted)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 10)
        } else if let errorMessage = searchModel.errorMessage {
            Text(errorMessage)
                .qiankunjieFont(.metaCaption)
                .foregroundStyle(palette.semanticError)
                .padding(.horizontal, 11)
                .padding(.vertical, 10)
        } else if articles.isEmpty {
            Text("没有匹配的文章")
                .qiankunjieFont(.metaCaption)
                .foregroundStyle(palette.inkMuted)
                .padding(.horizontal, 11)
                .padding(.vertical, 10)
        } else {
            ForEach(Array(articles.enumerated()), id: \.element.id) { index, article in
                articleRow(article, index: index)
                    .id("article-\(article.id)")
            }
        }
    }

    private func articleRow(_ article: ArticleCard, index: Int) -> some View {
        let isSelected = selectedIndex == index

        return Button {
            onSelectArticle(article)
        } label: {
            HStack(spacing: 10) {
                if CompactArticleListView.isWeChatArticle(
                    source: article.source,
                    originalURL: article.originalURL
                ) {
                    BrandAssetName.wechatSource.image
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 13, height: 13)
                        .frame(width: 16)
                } else {
                    Image(systemName: "doc.text")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(isSelected ? palette.accentGold : palette.inkMuted)
                        .frame(width: 16)
                }

                Text(article.decodedTitle ?? "未命名文章")
                    .qiankunjieFont(.listTitle)
                    .foregroundStyle(palette.inkPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .layoutPriority(1)

                Spacer(minLength: 12)

                Text(article.source ?? "未知来源")
                    .qiankunjieFont(.metaCaption)
                    .foregroundStyle(palette.inkMuted)
                    .lineLimit(1)
                    .frame(maxWidth: 150, alignment: .trailing)
            }
            .padding(.horizontal, 11)
            .frame(height: 36)
            .background(
                isSelected ? palette.accentSoftPill : Color.clear,
                in: RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .onHover { hovering in
            if hovering {
                selectedIndex = index
            }
        }
    }

    private func commandRow(_ command: CommandPaletteCommand, index: Int) -> some View {
        let isSelected = selectedIndex == index

        return Button {
            run(command)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: command.systemImage)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(isSelected ? palette.accentGold : palette.inkMuted)
                    .frame(width: 16)

                Text(command.title)
                    .qiankunjieFont(.uiBody)
                    .foregroundStyle(palette.inkPrimary)
                    .lineLimit(1)

                if let subtitle = command.subtitle {
                    Text(subtitle)
                        .qiankunjieFont(.metaCaption)
                        .foregroundStyle(palette.inkMuted)
                        .lineLimit(1)
                }

                Spacer(minLength: 12)

                if let shortcut = command.shortcut {
                    Text(shortcut)
                        .qiankunjieFont(.metaCaption)
                        .monospaced()
                        .foregroundStyle(palette.inkSecondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(palette.subtleFill, in: RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous))
                }
            }
            .padding(.horizontal, 11)
            .frame(height: 34)
            .background(
                isSelected ? palette.accentSoftPill : Color.clear,
                in: RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .onHover { hovering in
            if hovering {
                selectedIndex = index
            }
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .qiankunjieFont(.metaCaption)
            .fontWeight(.semibold)
            .foregroundStyle(palette.inkMuted)
            .padding(.horizontal, 11)
            .padding(.top, 4)
            .padding(.bottom, 3)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var footer: some View {
        HStack(spacing: 12) {
            Text("↑↓ 选择")
            Text("↩ 打开")
            Text("esc 关闭")
            Spacer(minLength: 0)
            if !trimmedQuery.isEmpty {
                Text("共 \(searchModel.total) 篇")
                    .monospacedDigit()
            }
        }
        .qiankunjieFont(.metaCaption)
        .foregroundStyle(palette.inkMuted)
        .padding(.horizontal, 18)
        .frame(height: 34)
        .background(palette.subtleFill.opacity(0.6))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(palette.hairline)
                .frame(height: 1)
        }
    }

    private var selectedItemID: String? {
        if selectedIndex < articles.count {
            return "article-\(articles[selectedIndex].id)"
        }
        let commandIndex = selectedIndex - articles.count
        guard visibleCommands.indices.contains(commandIndex) else { return nil }
        return visibleCommands[commandIndex].id
    }

    private func updateSearch() async {
        selectedIndex = 0
        let trimmed = trimmedQuery
        guard !trimmed.isEmpty else {
            searchModel.clearSearch()
            return
        }

        try? await Task.sleep(for: .milliseconds(220))
        guard !Task.isCancelled else { return }
        searchModel.searchDraft = trimmed
        searchModel.submitSearch()
        await searchModel.load(reset: true)
    }

    private func moveSelection(_ offset: Int) {
        guard itemCount > 0 else { return }
        selectedIndex = min(max(selectedIndex + offset, 0), itemCount - 1)
    }

    private func clampSelection() {
        guard itemCount > 0 else {
            selectedIndex = 0
            return
        }
        selectedIndex = min(selectedIndex, itemCount - 1)
    }

    private func activateSelection() {
        if selectedIndex < articles.count {
            onSelectArticle(articles[selectedIndex])
            return
        }

        let commandIndex = selectedIndex - articles.count
        guard visibleCommands.indices.contains(commandIndex) else { return }
        run(visibleCommands[commandIndex])
    }

    private func run(_ command: CommandPaletteCommand) {
        close()
        command.action()
    }

    private func close() {
        searchModel.clearSearch()
        onClose()
    }

    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let handled = MainActor.assumeIsolated { () -> Bool in
                // 中文输入法组词时的回车/方向键属于候选词操作，不能触发命令。
                if let editor = NSApp.keyWindow?.firstResponder as? NSTextView,
                   editor.hasMarkedText() {
                    return false
                }
                switch event.keyCode {
                case 125:
                    moveSelection(1)
                    return true
                case 126:
                    moveSelection(-1)
                    return true
                case 36:
                    activateSelection()
                    return true
                case 53:
                    close()
                    return true
                default:
                    return false
                }
            }
            return handled ? nil : event
        }
    }

    private func removeKeyMonitor() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
    }
}
