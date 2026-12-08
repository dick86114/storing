import QiankunjieCollect
import QiankunjieCore
import QiankunjieDesignSystem
import SwiftUI

/// 历史任务列表栏，选中任务后在右侧显示正文或失败详情。
struct CollectHistoryView: View {
    @Bindable var model: CollectModel
    let onSelectJob: @MainActor (CollectJob) -> Void
    var selectedArticleID: Int?
    var selectedFailedJobID: Int?
    var showsTrafficLightClearance: Bool = false
    var onShowSidebar: (() -> Void)? = nil
    /// 未登录时点击「登录」。
    var onRequestLogin: () -> Void = {}
    @Environment(\.qiankunjiePalette) private var palette
    @State private var isRefreshHovered = false

    var body: some View {
        VStack(spacing: 0) {
            if model.userID == nil {
                guestView
            } else {
                toolbar

                CollectTasksView(
                    model: model,
                    selectedArticleID: selectedArticleID,
                    selectedFailedJobID: selectedFailedJobID,
                    onSelectJob: onSelectJob
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(palette.listBackground)
    }

    private var toolbar: some View {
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

            VStack(alignment: .leading, spacing: 2) {
                Text("采集历史")
                    .qiankunjieFont(.titleMedium)
                    .foregroundStyle(palette.inkPrimary)

                Text(subtitle)
                    .qiankunjieFont(.labelMedium)
                    .foregroundStyle(palette.inkSecondary)
                    .lineLimit(1)
            }
            .layoutPriority(1)

            Spacer(minLength: 12)

            Button {
                NotificationCenter.default.post(name: .qiankunjieOpenCollect, object: nil)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus.rectangle.on.rectangle")
                        .font(.system(size: 11, weight: .medium))
                    Text("采集")
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                }
                .foregroundStyle(palette.accentGold)
                .padding(.horizontal, 9)
                .frame(height: 28)
                .background(
                    RoundedRectangle(cornerRadius: QiankunjieRadius.control)
                        .fill(palette.accentSoftPill)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: QiankunjieRadius.control)
                        .strokeBorder(palette.accentBorder)
                }
            }
            .buttonStyle(QiankunjiePlainButtonStyle())
            .help("粘贴公开网页链接开始采集")

            refreshButton
            clearFinishedButton
        }
        .padding(.leading, showsTrafficLightClearance ? 78 : 16)
        .padding(.trailing, 16)
        .frame(height: 48)
        .background {
            palette.listBackground
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(palette.hairline)
                .frame(height: 1)
        }
    }

    private var subtitle: String {
        guard !model.jobs.isEmpty else { return "还没有采集记录" }

        let running = model.jobs.filter { $0.status == "pending" || $0.status == "running" }.count
        var parts = ["共 \(model.jobs.count) 条"]
        if running > 0 {
            parts.append("\(running) 个进行中")
        }
        if model.hasMore {
            parts.append("可继续加载")
        }
        return parts.joined(separator: " · ")
    }

    private var refreshButton: some View {
        Button {
            Task {
                await model.refreshJobs()
            }
        } label: {
            ZStack {
                if model.isRefreshingJobs {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .medium))
                        .scaleEffect(isRefreshHovered ? 1.08 : 1)
                        .foregroundStyle(
                            isRefreshHovered
                                ? palette.accentGold
                                : palette.inkSecondary
                        )
                }
            }
            .frame(width: 28, height: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .background { controlSurface }
        .onHover { hovering in
            isRefreshHovered = hovering
        }
        .disabled(
            model.isRefreshingJobs
                || model.isLoadingMoreJobs
                || model.isClearingFinishedJobs
        )
        .help("刷新任务")
    }

    private var clearFinishedButton: some View {
        Button {
            model.isClearConfirmationPresented = true
        } label: {
            Image(systemName: "trash.slash")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.inkSecondary)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .background { controlSurface }
        .disabled(
            model.jobs.isEmpty
                || model.isRefreshingJobs
                || model.isLoadingMoreJobs
                || model.isClearingFinishedJobs
        )
        .help("清理已完成和失败的任务")
    }

    private var controlSurface: some View {
        RoundedRectangle(cornerRadius: QiankunjieRadius.control)
            .fill(palette.elevatedSurface)
            .overlay {
                RoundedRectangle(cornerRadius: QiankunjieRadius.control)
                    .strokeBorder(palette.hairline)
            }
    }

    private var guestView: some View {
        ContentUnavailableView(
            "请先登录",
            systemImage: "person.badge.key",
            description: Text("登录后可以查看历史采集任务")
        )
    }
}

struct CollectJobRow: View {
    let job: CollectJob
    /// 右侧是否正显示这条任务的内容。
    var isSelected = false
    var isMutating = false
    var onSelect: (() -> Void)?
    var onRetry: (() -> Void)?
    var onDelete: (() -> Void)?
    @Environment(\.qiankunjiePalette) private var palette
    @State private var isHovered = false

    private var diagnostics: CollectFailureDiagnostics { CollectFailureDiagnostics(job: job) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                statusIcon

                VStack(alignment: .leading, spacing: 5) {
                    Text(diagnostics.displayTitle)
                        .qiankunjieFont(.titleMedium)
                        .foregroundStyle(palette.inkPrimary)
                        .lineLimit(2)
                        .truncationMode(.tail)

                    HStack(spacing: 8) {
                        Text(displayStatus)

                        if let host = displayHost {
                            Label(host, systemImage: "link")
                        }

                        if let date = displayDate {
                            Label(date.formatted(.relative(presentation: .named)), systemImage: "clock")
                        }
                    }
                    .qiankunjieFont(.labelMedium)
                    .foregroundStyle(palette.inkSecondary)
                    .lineLimit(1)

                    if job.status == "failed" {
                        Text(diagnostics.summary)
                            .qiankunjieFont(.bodyMedium)
                            .foregroundStyle(palette.semanticError)
                            .lineLimit(3)

                        if let hint = diagnostics.hint {
                            Text(hint)
                                .qiankunjieFont(.labelMedium)
                                .foregroundStyle(palette.inkSecondary)
                        }
                    }
                }

                Spacer(minLength: 0)

                if onDelete != nil, job.isTerminal {
                    Button(action: deleteJob) {
                        Image(systemName: "trash")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(palette.inkMuted)
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(QiankunjiePlainButtonStyle())
                    .opacity(isHovered || isSelected ? 0.88 : 0)
                    .allowsHitTesting(isHovered || isSelected)
                    .help("删除任务")
                    .accessibilityLabel("删除任务")
                }
            }

            if onRetry != nil, job.status == "failed" {
                HStack(spacing: 8) {
                    Button(action: retryJob) {
                        HStack(spacing: 6) {
                            if isMutating {
                                ProgressView()
                                    .controlSize(.small)
                            } else {
                                Image(systemName: "arrow.clockwise")
                            }
                            Text(isMutating ? "正在重试" : "重试")
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(isMutating)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            GlassSurface(role: .control, cornerRadius: QiankunjieRadius.control) {
                Color.clear
            }
        }
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                    .strokeBorder(
                        palette.accentGold,
                        lineWidth: 1.5
                    )
            }
        }
        .contentShape(Rectangle())
        .focusable(onSelect != nil)
        .focusEffectDisabled()
        .onKeyPress(.return) {
            guard onSelect != nil else { return .ignored }
            onSelect?()
            return .handled
        }
        .onKeyPress(.space) {
            guard onSelect != nil else { return .ignored }
            onSelect?()
            return .handled
        }
        .onTapGesture { onSelect?() }
        .qiankunjieInteractiveHover(isActive: onSelect != nil)
        .onHover { isHovered = $0 }
        .onDisappear { isHovered = false }
        .help(onSelect == nil ? "" : job.status == "failed" ? "在右侧查看失败详情" : "在右侧打开正文")
        .accessibilityAddTraits(onSelect == nil ? [] : .isButton)
        .accessibilityAction {
            onSelect?()
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var statusIcon: some View {
        Group {
            switch job.status {
            case "completed":
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(palette.accentGold)
            case "failed":
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(palette.semanticError)
            default:
                ProgressView()
                    .controlSize(.small)
            }
        }
        .frame(width: 22)
    }

    /// 任务来源域名（与资料库列表行的「来源」位置一致）。
    private var displayHost: String? {
        URL(string: job.normalizedURL)?.host ?? URL(string: job.url)?.host
    }

    /// 任务时间：完成后取完成时间，否则取创建时间。
    private var displayDate: Date? {
        job.finishedAt ?? job.createdAt
    }

    private var displayStatus: String {
        switch job.status {
        case "pending": "排队中"
        case "running": "采集中 · \(job.stage)"
        case "completed": "采集完成"
        case "failed": "采集失败"
        default: job.status
        }
    }

    private func retryJob() {
        onRetry?()
    }

    private func deleteJob() {
        onDelete?()
    }
}

/// 采集历史页未选中任务时的右侧详情空态。
struct CollectHistoryEmptyDetailView: View {
    let isAuthenticated: Bool
    var showsTrafficLightClearance: Bool = false
    var onShowSidebar: (() -> Void)? = nil
    let onCollect: () -> Void
    let onLogin: () -> Void

    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        VStack(spacing: 0) {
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

                Spacer(minLength: 0)
            }
            .padding(.leading, showsTrafficLightClearance ? 78 : 16)
            .padding(.trailing, 16)
            .frame(height: 48)
            .background {
                palette.canvasBackground
                MainWindowDragArea()
            }

            Spacer(minLength: 24)

            VStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(palette.accentSoftPill)
                        .frame(width: 44, height: 44)
                    Circle()
                        .strokeBorder(palette.accentBorder, lineWidth: 1)
                        .frame(width: 44, height: 44)
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(palette.accentGold)
                }

                VStack(spacing: 6) {
                    Text(isAuthenticated ? "选择一条采集记录" : "登录后查看采集历史")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(palette.inkPrimary)

                    Text(
                        isAuthenticated
                            ? "在左侧点选已完成任务阅读原文，或点选失败任务查看诊断与重试建议。"
                            : "登录账号后，可同步网页采集队列、查看失败诊断并一键重试。"
                    )
                    .font(.system(size: 13))
                    .foregroundStyle(palette.inkSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                }

                Button(action: isAuthenticated ? onCollect : onLogin) {
                    HStack(spacing: 6) {
                        Image(systemName: isAuthenticated ? "plus.rectangle.on.rectangle" : "person.badge.key")
                            .font(.system(size: 12, weight: .medium))
                        Text(isAuthenticated ? "新建采集" : "登录")
                            .font(.system(size: 13, weight: .medium))
                    }
                    .foregroundStyle(palette.accentGold)
                    .padding(.horizontal, 14)
                    .frame(height: 32)
                    .background(
                        RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                            .fill(palette.accentSoftPill)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                            .strokeBorder(palette.accentBorder, lineWidth: 1)
                    }
                }
                .buttonStyle(QiankunjiePlainButtonStyle())
                .padding(.top, 4)
            }
            .frame(maxWidth: 420)
            .padding(.horizontal, 32)

            Spacer(minLength: 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.canvasBackground)
    }
}
