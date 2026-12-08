import AppKit
import QiankunjieCore
import QiankunjieDesignSystem
import SwiftUI
import UniformTypeIdentifiers

struct CollectFailureDetailView: View {
    let job: CollectJob
    var isRetrying = false
    var showsTrafficLightClearance = false
    var onShowSidebar: (() -> Void)? = nil
    var onRetry: (() -> Void)?
    let onClose: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.qiankunjiePalette) private var palette
    @State private var exportError: String?
    @State private var didCopyLink = false
    @State private var showsDiagnosticsLog = false

    private var diagnostics: CollectFailureDiagnostics { CollectFailureDiagnostics(job: job) }

    var body: some View {
        VStack(spacing: 0) {
            header
            ThinScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    titleBlock
                    summaryBlock
                    timelineBlock
                    diagnosticsLogBlock
                    metadataBlock
                }
                .frame(maxWidth: 760, alignment: .leading)
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(palette.inkPrimary)
        .background(palette.canvasBackground)
        .modifier(CollectTaskLinkContextMenu(job: job))
        .alert("无法导出错误日志", isPresented: Binding(
            get: { exportError != nil },
            set: { if !$0 { exportError = nil } }
        )) {
            Button("好", role: .cancel) { exportError = nil }
        } message: {
            Text(exportError ?? "")
        }
    }

    private var titleBlock: some View {
        HStack(alignment: .top, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text(diagnostics.displayTitle)
                    .qiankunjieFont(.sectionTitle)
                    .lineLimit(3)
                    .textSelection(.enabled)

                if let displayURL = diagnostics.displayURL {
                    Text(displayURL)
                        .qiankunjieFont(.metaCaption)
                        .foregroundStyle(palette.inkMuted)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 8) {
                Button(action: copyLink) {
                    Label(didCopyLink ? "已复制" : "复制链接", systemImage: didCopyLink ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(.bordered)
                .disabled(CollectTaskLink.url(for: job) == nil)
                .help("复制原始任务链接")

                Button(action: retry) {
                    HStack(spacing: 6) {
                        if isRetrying {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                        Text(isRetrying ? "正在重试" : "一键重试抓取")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.accentGold)
                .foregroundStyle(palette.onAccentGold)
                .disabled(isRetrying || onRetry == nil)
                .help("重新提交这条采集任务")
            }
            .fixedSize()
        }
    }

    private var summaryBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("失败原因")
                .qiankunjieFont(.uiBody)
                .fontWeight(.semibold)
                .accessibilityAddTraits(.isHeader)

            Text(diagnostics.summary)
                .qiankunjieFont(.uiBody)
                .textSelection(.enabled)

            if let hint = diagnostics.hint {
                Text(hint)
                    .qiankunjieFont(.metaCaption)
                    .foregroundStyle(palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.semanticError.opacity(colorScheme == .dark ? 0.14 : 0.07))
        .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous)
                .strokeBorder(palette.semanticError.opacity(0.24))
        }
    }

    private var timelineBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("抓取阶段")
                .qiankunjieFont(.uiBody)
                .fontWeight(.semibold)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: 8) {
                ForEach(diagnostics.steps) { step in
                    timelineRow(step)
                }
            }
        }
    }

    private func timelineRow(_ step: CollectDiagnosticsStep) -> some View {
        HStack(alignment: .top, spacing: 12) {
            statusIcon(step.status)
                .frame(width: 18, height: 18)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 4) {
                Text(step.name)
                    .qiankunjieFont(.uiBody)
                    .fontWeight(.medium)
                    .foregroundStyle(palette.inkPrimary)

                if let outcome = step.outcome, !outcome.isEmpty {
                    Text(outcome)
                        .qiankunjieFont(.metaCaption)
                        .foregroundStyle(
                            step.status == .failure
                                ? palette.semanticError
                                : palette.inkSecondary
                        )
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 12)

            if let durationText = step.durationText {
                Text(durationText)
                    .qiankunjieFont(.metaCaption)
                    .monospacedDigit()
                    .foregroundStyle(palette.inkMuted)
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            step.status == .failure
                ? palette.semanticError.opacity(colorScheme == .dark ? 0.13 : 0.065)
                : palette.subtleFill
        )
        .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous)
                .strokeBorder(
                    step.status == .failure
                        ? palette.semanticError.opacity(0.26)
                        : palette.hairline
                )
        }
    }

    private func statusIcon(_ status: CollectDiagnosticsStepStatus) -> some View {
        Group {
            switch status {
            case .success:
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(palette.accentJade)
            case .skipped:
                Image(systemName: "minus.circle")
                    .foregroundStyle(palette.inkMuted)
            case .failure:
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(palette.semanticError)
            }
        }
        .font(.system(size: 13, weight: .semibold))
        .accessibilityLabel(statusLabel(status))
    }

    private func statusLabel(_ status: CollectDiagnosticsStepStatus) -> String {
        switch status {
        case .success: "成功"
        case .skipped: "跳过"
        case .failure: "失败"
        }
    }

    @ViewBuilder
    private var diagnosticsLogBlock: some View {
        let logText = diagnostics.additionalLogText
            ?? diagnostics.details.joined(separator: "\n")

        if !logText.isEmpty {
            DisclosureGroup("展开脱敏诊断日志", isExpanded: $showsDiagnosticsLog) {
                Text(logText)
                    .qiankunjieFont(.metaCaption)
                    .monospaced()
                    .foregroundStyle(palette.inkSecondary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(palette.subtleFill)
                    .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous))
                    .padding(.top, 8)
            }
            .qiankunjieFont(.uiBody)
            .foregroundStyle(palette.inkSecondary)
        }
    }

    private var metadataBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("任务信息")
                .qiankunjieFont(.uiBody)
                .fontWeight(.semibold)
                .accessibilityAddTraits(.isHeader)

            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
                ForEach(diagnostics.metadata, id: \.label) { field in
                    GridRow {
                        Text(field.label)
                            .foregroundStyle(palette.inkMuted)
                        Text(field.value)
                            .textSelection(.enabled)
                    }
                }
            }
            .qiankunjieFont(.metaCaption)
        }
    }

    private var header: some View {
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

            Label("采集失败", systemImage: "exclamationmark.triangle.fill")
                .qiankunjieFont(.uiBody)
                .fontWeight(.semibold)
                .foregroundStyle(palette.semanticError)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button(action: exportLog) {
                Label("导出错误日志", systemImage: "square.and.arrow.up")
            }
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.borderless)
            .help("关闭失败详情")
            .accessibilityLabel("关闭失败详情")
        }
        .padding(.leading, showsTrafficLightClearance ? 78 : 16)
        .padding(.trailing, 16)
        .frame(height: 48)
        .background {
            palette.subtleFill
            MainWindowDragArea()
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(palette.hairline)
                .frame(height: 1)
        }
    }

    private func copyLink() {
        guard let link = CollectTaskLink.url(for: job) else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(link.absoluteString, forType: .string)
        didCopyLink = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.5))
            didCopyLink = false
        }
    }

    private func retry() {
        guard !isRetrying else { return }
        onRetry?()
    }

    private func exportLog() {
        let report = diagnostics.exportText(
            appVersion: QiankunjieMacMetadata.appVersion,
            systemVersion: ProcessInfo.processInfo.operatingSystemVersionString
        )
        let panel = NSSavePanel()
        panel.nameFieldStringValue = diagnostics.suggestedFilename
        panel.allowedContentTypes = [.plainText]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let destination = panel.url else { return }

        do {
            try Data(report.utf8).write(to: destination, options: .atomic)
            NSWorkspace.shared.activateFileViewerSelecting([destination])
        } catch {
            exportError = error.localizedDescription
        }
    }
}
