import AppKit
import QiankunjieCore
import QiankunjieDesignSystem
import QiankunjieReader
import SwiftUI

/// 阅读器唯一的 48pt 工具栏：左侧专注与面包屑，右侧原文/深度解析分段、正文宽度切换、收藏、归档与更多。
struct ReaderToolbar: View {
    let article: ReaderArticle
    let breadcrumb: String
    let isGuest: Bool
    let isDeepAnalysisPresented: Bool
    let deepAnalysisSummary: DeepAnalysisSummary?
    let hasDeepAnalysisReport: Bool
    let isDeepAnalysisRunning: Bool
    let isFocusMode: Bool
    var contentWidth: ReaderContentWidthPreference = .normal
    var onContentWidthChange: (ReaderContentWidthPreference) -> Void = { _ in }
    /// 采集历史中的正文由任务详情打开，隐藏分段切换、收藏与归档等阅读专用控件。
    var showsReadingControls = true
    var showsTrafficLightClearance = false
    var isExportingArticle = false
    var onExportArticle: (ArticleExportAction) -> Void = { _ in }
    var onPrepareExportObsidian: () -> Void = {}
    var onShowSidebar: (() -> Void)? = nil
    let onToggleFocus: () -> Void
    let onShowArticle: () -> Void
    let onShowDeepAnalysis: () -> Void
    let onRegenerateDeepAnalysis: () -> Void
    let onAction: (ReaderArticleAction) -> Void
    let onRename: () -> Void
    let onCopyTitle: () -> Void
    let onChangeCategory: () -> Void
    let onShowCategoryReason: () -> Void
    let onExportDeepAnalysis: () -> Void
    let onDeleteDeepAnalysis: () -> Void

    @Environment(\.colorScheme) private var colorScheme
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
                .fixedSize()
                .layoutPriority(2)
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
            .fixedSize()
            .layoutPriority(2)
            .help(isFocusMode ? "退出专注模式（⌘\\）" : "专注模式（⌘\\）")
            .accessibilityLabel(isFocusMode ? "退出专注模式" : "进入专注模式")

            Text(breadcrumb)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.inkMuted)
                .lineLimit(1)
                .truncationMode(.tail)
                .layoutPriority(1)
                .help(breadcrumb)

            // 只有中间空白区可拖动窗口，避免拖拽层盖住收藏、归档与更多菜单的点击。
            Color.clear
                .frame(minWidth: 12, maxWidth: .infinity, maxHeight: .infinity)
                .background(MainWindowDragArea())

            if showsReadingControls {
                segmentedControl
                    .fixedSize()
                    .layoutPriority(2)

                if !isDeepAnalysisPresented {
                    contentWidthControl
                        .fixedSize()
                        .layoutPriority(2)
                }

                favoriteButton
                    .fixedSize()
                    .layoutPriority(2)
                archiveButton
                    .fixedSize()
                    .layoutPriority(2)
            }

            moreMenu
                .fixedSize()
                .layoutPriority(2)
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

    private var segmentedControl: some View {
        HStack(spacing: 2) {
            segmentButton(
                title: "原文阅读",
                isSelected: !isDeepAnalysisPresented,
                gold: false,
                action: onShowArticle
            )

            segmentButton(
                title: "✦ 深度解析",
                isSelected: isDeepAnalysisPresented,
                gold: true,
                action: onShowDeepAnalysis
            )
        }
        .padding(3)
        .background(palette.subtleFill)
        .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                .strokeBorder(palette.hairline)
        }
    }

    private func segmentButton(
        title: String,
        isSelected: Bool,
        gold: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                if gold, isDeepAnalysisRunning {
                    ProgressView()
                        .controlSize(.mini)
                }
            }
            .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
            .foregroundStyle(segmentForeground(isSelected: isSelected, gold: gold))
            .padding(.horizontal, 11)
            .frame(height: 24)
            .background {
                RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                    .fill(segmentFill(isSelected: isSelected, gold: gold))
            }
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                        .strokeBorder(
                            gold ? palette.accentBorder : palette.hairlineStrong,
                            lineWidth: 1
                        )
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func segmentForeground(isSelected: Bool, gold: Bool) -> Color {
        guard isSelected else { return palette.inkMuted }
        return gold ? palette.accentGold : palette.inkPrimary
    }

    private func segmentFill(isSelected: Bool, gold: Bool) -> Color {
        guard isSelected else { return .clear }
        if gold {
            return palette.accentSoftPill
        }
        return colorScheme == .dark ? palette.hairlineStrong : palette.elevatedSurface
    }

    private var contentWidthControl: some View {
        HStack(spacing: 2) {
            contentWidthButton(
                .normal,
                systemImage: "arrow.right.and.line.vertical.and.arrow.left"
            )
            contentWidthButton(
                .wide,
                systemImage: "arrow.left.and.line.vertical.and.arrow.right"
            )
        }
        .padding(3)
        .background(palette.subtleFill)
        .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                .strokeBorder(palette.hairline)
        }
    }

    private func contentWidthButton(
        _ preference: ReaderContentWidthPreference,
        systemImage: String
    ) -> some View {
        let isSelected = contentWidth == preference

        return Button {
            onContentWidthChange(preference)
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(isSelected ? palette.onAccentGold : palette.inkSecondary)
                .frame(width: 24, height: 24)
                .background {
                    RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                        .fill(isSelected ? palette.accentGold : .clear)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .accessibilityLabel("\(preference.displayName)正文宽度")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .help("正文宽度：\(preference.displayName)")
    }

    private var favoriteButton: some View {
        Button {
            onAction(.favorite)
        } label: {
            Image(systemName: article.isFavorited ? "star.fill" : "star")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(article.isFavorited ? palette.accentGold : palette.inkSecondary)
                .frame(width: 28, height: 28)
                .background {
                    Circle()
                        .fill(article.isFavorited ? palette.accentSoftPill : .clear)
                }
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .disabled(isGuest)
        .help(article.isFavorited ? "取消收藏（S）" : "收藏（S）")
        .accessibilityLabel(article.isFavorited ? "取消收藏" : "收藏")
    }

    private var archiveButton: some View {
        Button {
            onAction(article.isArchived ? .inbox : .archive)
        } label: {
            Image(systemName: article.isArchived ? "tray.and.arrow.down.fill" : "archivebox")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(article.isArchived ? palette.accentJade : palette.inkSecondary)
                .frame(width: 28, height: 28)
                .background {
                    Circle()
                        .fill(article.isArchived ? palette.accentSoftPill : .clear)
                }
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .disabled(isGuest)
        .help(article.isArchived ? "移回收件箱（E）" : "归档并分类（E）")
        .accessibilityLabel(article.isArchived ? "移回收件箱" : "归档")
    }

    private var moreMenu: some View {
        Menu {
            Button(action: onRename) {
                Label("修改标题…", systemImage: "pencil")
            }
            Button(action: onCopyTitle) {
                Label("复制标题", systemImage: "doc.on.doc")
            }
            if let summary = article.aiSummary?
                .trimmingCharacters(in: .whitespacesAndNewlines),
               !summary.isEmpty {
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(summary, forType: .string)
                } label: {
                    Label("复制 AI 摘要", systemImage: "doc.on.clipboard")
                }
            }
            if article.isArchived {
                Button(action: onChangeCategory) {
                    Label("修改分类…", systemImage: "folder")
                }
            }
            if article.categoryResult?.reason?.isEmpty == false {
                Button(action: onShowCategoryReason) {
                    Label("AI 分类依据", systemImage: "info.circle")
                }
            }

            Divider()

            Button {
                onAction(.refetch)
            } label: {
                Label("重新抓取正文", systemImage: "arrow.clockwise")
            }
            Button {
                onAction(.regenerateAI)
            } label: {
                Label("重新生成 AI 摘要", systemImage: "sparkles")
            }
            .disabled(isGuest)

            if hasDeepAnalysisReport || deepAnalysisSummary != nil {
                Button(action: onRegenerateDeepAnalysis) {
                    Label("重新生成深度解析", systemImage: "arrow.triangle.2.circlepath")
                }
                .disabled(isGuest || isDeepAnalysisRunning)
            }

            Button {
                onAction(article.isPublished ? .unpublish : .publish)
            } label: {
                Label(
                    article.isPublished ? "取消公开" : "公开到网页",
                    systemImage: article.isPublished ? "globe.badge.chevron.backward" : "globe"
                )
            }
            .disabled(isGuest)

            if let originalURL = article.originalURL.flatMap(URL.init(string:)) {
                Button {
                    onAction(.openOriginal(originalURL))
                } label: {
                    Label("打开原始网页", systemImage: "safari")
                }
            }

            Divider()

            ArticleExportMenu(
                article: article,
                showsTitleInMenu: true,
                isExporting: isExportingArticle,
                onSelectAction: onExportArticle,
                onSelectObsidian: onPrepareExportObsidian
            )

            if hasDeepAnalysisReport {
                Button(action: onExportDeepAnalysis) {
                    Label("导出深度报告到 Obsidian", systemImage: "square.and.arrow.down")
                }
                Button(role: .destructive, action: onDeleteDeepAnalysis) {
                    Label("删除深度解析", systemImage: "trash")
                }
            }

            Divider()

            Button(role: .destructive) {
                onAction(.delete)
            } label: {
                Label("删除文章", systemImage: "trash")
            }
            .disabled(isGuest)
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(palette.inkSecondary)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .help("更多操作")
        .accessibilityLabel("更多操作")
    }
}

enum ReaderArticleAction: Identifiable, Equatable {
    case favorite
    case archive
    case inbox
    case publish
    case unpublish
    case refetch
    case regenerateAI
    case deepAnalysis
    case delete
    case deletePermanent
    case openOriginal(URL)

    var id: String {
        switch self {
        case .favorite: "favorite"
        case .archive: "archive"
        case .inbox: "inbox"
        case .publish: "publish"
        case .unpublish: "unpublish"
        case .refetch: "refetch"
        case .regenerateAI: "regenerate-ai"
        case .deepAnalysis: "deep-analysis"
        case .delete: "delete"
        case .deletePermanent: "delete-permanent"
        case .openOriginal: "open-original"
        }
    }

    var confirmationTitle: String {
        switch self {
        case .archive: "归档这篇文章并分类？"
        case .inbox: "移回收件箱？"
        case .publish: "公开这篇文章？"
        case .unpublish: "取消公开？"
        case .refetch: "重新抓取正文？"
        case .regenerateAI: "重新生成 AI 信息？"
        case .deepAnalysis: "生成深度报告？"
        case .delete: "删除这篇文章？"
        case .deletePermanent: "彻底删除这篇文章？"
        case .openOriginal: "打开原始网页？"
        case .favorite: ""
        }
    }

    var confirmationMessage: String {
        switch self {
        case .archive: "文章会进入归档。下一步可选择分类，或交给 AI 判断。"
        case .inbox: "文章会从归档移回收件箱。"
        case .publish: "公开后游客可以访问这篇文章。"
        case .unpublish: "取消后公开链接将不可访问。"
        case .refetch: "服务端会覆盖当前正文和封面。"
        case .regenerateAI: "当前 AI 摘要和标签会被替换。"
        case .deepAnalysis: "AI 会异步解析全文，生成核心论点、关键数据、不同观点和行动指引。任务完成后会通过通知和文章列表标记提醒你。"
        case .delete: "文章会从资料库中移除。"
        case .deletePermanent: "正文、媒体和元数据会从服务器彻底清除，无法恢复。"
        case .openOriginal: "网页将在默认浏览器中打开。"
        case .favorite: ""
        }
    }

    var buttonTitle: String {
        switch self {
        case .archive: "归档并分类"
        case .inbox: "移回收件箱"
        case .publish: "公开"
        case .unpublish: "取消公开"
        case .refetch: "重新抓取"
        case .regenerateAI: "重新生成"
        case .deepAnalysis: "生成报告"
        case .delete: "删除"
        case .deletePermanent: "彻底删除"
        case .openOriginal: "打开原文"
        case .favorite: "收藏"
        }
    }

    var isDestructive: Bool {
        switch self {
        case .delete, .refetch, .regenerateAI, .unpublish:
            true
        default:
            false
        }
    }
}
