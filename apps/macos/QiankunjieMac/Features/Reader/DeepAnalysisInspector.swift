import QiankunjieCore
import QiankunjieDesignSystem
import QiankunjieReader
import SwiftUI

struct DeepAnalysisArticleContext: Equatable {
    let title: String?
    let author: String?
    let source: String?
    let publishTime: Date?
    let coverImageURL: URL?
}

enum DeepAnalysisEntryAction: Equatable {
    case viewReport
    case confirmGeneration

    static func of(
        summary: DeepAnalysisSummary?,
        hasReport: Bool = false
    ) -> DeepAnalysisEntryAction {
        hasReport || summary?.hasDeepAnalysis == true ? .viewReport : .confirmGeneration
    }
}

enum DeepAnalysisInspector {
    static let sections = DeepAnalysisSection.allCases.map(\.title)

    struct Root: View {
        let record: DeepAnalysisReportRecord?
        let summary: DeepAnalysisSummary?
        let article: DeepAnalysisArticleContext
        let offline: Bool
        let onClose: () -> Void
        let onGenerate: () -> Void
        let onRetry: () -> Void
        let onDelete: () -> Void
        var showsToolbar: Bool = true
        var onExportObsidian: () -> Void = {}

        @Environment(\.colorScheme) private var colorScheme
        @State private var confirmAction: DeepAnalysisConfirmAction?
        @State private var showsFailureReason = false

        private var presentation: DeepAnalysisPresentation {
            DeepAnalysisPresentation.of(summary?.status)
        }

        private var report: DeepAnalysisReport? {
            record?.reportJson
        }

        var body: some View {
            VStack(spacing: 0) {
                if showsToolbar {
                    toolbar
                    Divider()
                }
                if let report {
                    DeepAnalysisReportView(
                        report: report,
                        record: record,
                        summary: summary,
                        article: article,
                        presentation: presentation,
                        offline: offline,
                        onGenerate: { confirmAction = .regenerate },
                        onExportObsidian: onExportObsidian
                    )
                } else {
                    DeepAnalysisEmptyState(
                        summary: summary,
                        offline: offline,
                        onGenerate: onGenerate,
                        onRetry: onRetry
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(QiankunjieColors.background(for: colorScheme))
            .confirmationDialog(
                confirmAction?.title ?? "",
                isPresented: Binding(
                    get: { confirmAction != nil },
                    set: { if !$0 { confirmAction = nil } }
                ),
                titleVisibility: confirmAction == nil ? .hidden : .visible
            ) {
                Button(confirmAction?.confirmTitle ?? "确认", role: confirmAction == .delete ? .destructive : nil) {
                    let action = confirmAction
                    confirmAction = nil
                    if action == .regenerate {
                        onGenerate()
                    } else if action == .delete {
                        onDelete()
                    }
                }
                Button("取消", role: .cancel) {
                    confirmAction = nil
                }
            } message: {
                Text(confirmAction?.message ?? "")
            }
            .alert("深度报告生成失败", isPresented: $showsFailureReason) {
                Button("关闭", role: .cancel) {}
                Button("重新生成") {
                    showsFailureReason = false
                    onGenerate()
                }
            } message: {
                Text(failureReason)
            }
        }

        private var failureReason: String {
            let message = summary?.errorMessage?.trimmingCharacters(in: .whitespacesAndNewlines)
            return message?.isEmpty == false ? message ?? "" : "服务端未返回具体原因，可能是网络、AI 配置或任务执行异常。"
        }

        private var toolbar: some View {
            HStack(spacing: 12) {
                Button(action: onClose) {
                    Label("返回文章", systemImage: "chevron.left")
                }
                .buttonStyle(.borderless)
                .keyboardShortcut(.cancelAction)

                Divider()
                    .frame(height: 22)

                Image(systemName: "bubbles.and.sparkles.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 30, height: 30)
                    .background(
                        accent.opacity(0.12),
                        in: RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                    )

                VStack(alignment: .leading, spacing: 1) {
                    Text("AI 增强阅读")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(secondary)
                    Text("深度报告")
                        .font(.headline)
                }

                if presentation == .running || presentation == .failed || presentation == .idle {
                    Button(action: presentation == .failed ? { showsFailureReason = true } : {}) {
                        statusChip
                    }
                    .buttonStyle(QiankunjiePlainButtonStyle())
                    .disabled(presentation != .failed)
                    .help(presentation == .failed ? "查看失败原因" : statusText)
                    .accessibilityLabel(presentation == .failed ? "查看失败原因" : statusText)
                }

                if summary?.stale == true {
                    Label("基于旧版正文", systemImage: "clock.arrow.circlepath")
                        .font(.caption)
                        .foregroundStyle(secondary)
                }

                Spacer(minLength: 8)

                if presentation == .running {
                    ProgressView()
                        .controlSize(.small)
                    Text("新一版生成中")
                        .font(.caption)
                        .foregroundStyle(secondary)
                }

                if offline {
                    Label("离线缓存", systemImage: "wifi.slash")
                        .font(.caption)
                        .foregroundStyle(secondary)
                }

                if report != nil {
                    Button {
                        confirmAction = .regenerate
                    } label: {
                        Label("重新生成", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.bordered)
                    .disabled(offline || presentation == .running)
                    .help(
                        presentation == .running
                            ? "新一版报告生成中"
                            : "重新生成一份深度报告"
                    )

                    Button {
                        confirmAction = .delete
                    } label: {
                        Label("删除报告", systemImage: "trash")
                    }
                    .buttonStyle(.bordered)
                    .tint(errorColor)
                    .help("删除这篇文章的全部深度报告版本")
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 11)
            .background(QiankunjieColors.surface(for: colorScheme))
        }

        private var statusChip: some View {
            Text(statusText)
                .font(.caption.weight(.semibold))
                .foregroundStyle(statusColor)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(statusColor.opacity(0.12), in: Capsule())
        }

        private var statusText: String {
            switch presentation {
            case .idle: "未生成"
            case .running: "生成中"
            case .completed: "已生成"
            case .failed: "生成失败"
            }
        }

        private var statusColor: Color {
            switch presentation {
            case .failed: errorColor
            case .running, .completed: accent
            case .idle: secondary
            }
        }

        private var accent: Color {
            QiankunjieColors.accent(for: colorScheme)
        }

        private var secondary: Color {
            QiankunjieColors.onSurfaceVariant(for: colorScheme)
        }

        private var errorColor: Color {
            colorScheme == .dark
                ? QiankunjieColors.darkError
                : QiankunjieColors.lightError
        }
    }
}

private enum DeepAnalysisConfirmAction {
    case regenerate
    case delete

    var title: String {
        switch self {
        case .regenerate: "重新生成深度报告？"
        case .delete: "删除深度报告？"
        }
    }

    var confirmTitle: String {
        switch self {
        case .regenerate: "重新生成"
        case .delete: "删除"
        }
    }

    var message: String {
        switch self {
        case .regenerate:
            "AI 会基于当前正文创建新一版报告。生成完成前仍可阅读当前内容。"
        case .delete:
            "这篇文章的全部历史版本都会删除。删除后需要重新生成才能恢复。"
        }
    }
}

struct DeepAnalysisReportView: View {
    let report: DeepAnalysisReport
    let record: DeepAnalysisReportRecord?
    let summary: DeepAnalysisSummary?
    let article: DeepAnalysisArticleContext
    let presentation: DeepAnalysisPresentation
    let offline: Bool
    let onGenerate: () -> Void
    let onExportObsidian: () -> Void

    @Environment(\.qiankunjiePalette) private var palette
    @State private var activeAnchor = "summary"
    @State private var requestedAnchor: String?
    @State private var checkedActions: Set<Int> = []

    private var thoughts: [DeepAnalysisSection: String] {
        DeepAnalysisReportAnalytics.sectionThoughts(report)
    }

    private var evidence: DeepAnalysisEvidenceMix {
        DeepAnalysisReportAnalytics.evidenceMix(report)
    }

    private var stances: DeepAnalysisStanceMix {
        DeepAnalysisReportAnalytics.stanceMix(report)
    }

    private var band: DeepAnalysisAiWritingBand? {
        report.aiWriting.flatMap { DeepAnalysisReportAnalytics.aiWritingBand($0.score) }
    }

    private let toc: [(id: String, title: String, systemImage: String)] = [
        ("summary", "一段看懂", "text.quote"),
        ("aiWriting", "AI 写作倾向", "bubbles.and.sparkles"),
        ("arguments", "核心论证链", "lightbulb"),
        ("viewpoints", "立场光谱", "arrow.left.arrow.right"),
        ("actions", "可执行清单", "checkmark.circle"),
        ("facts-detail", "关键信息", "checkmark.seal"),
        ("reasoning", "推演路径", "list.number"),
        ("questions", "延伸问题", "questionmark.circle"),
        ("readingPath", "阅读路径", "map"),
    ]

    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 0) {
                if geometry.size.width >= 960 {
                    sidebar
                    Rectangle()
                        .fill(palette.hairline)
                        .frame(width: 1)
                }

                ScrollViewReader { proxy in
                    ScrollView {
                        reportContent(
                            minWidth: min(600, max(0, geometry.size.width - 64))
                        )
                            .frame(maxWidth: 740, alignment: .leading)
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 32)
                            .padding(.vertical, 26)
                    }
                    .background(palette.canvasBackground)
                    .onChange(of: requestedAnchor) { _, anchor in
                        guard let anchor else { return }
                        withAnimation(.easeOut(duration: 0.2)) {
                            proxy.scrollTo(anchor, anchor: .top)
                        }
                        requestedAnchor = nil
                    }
                }
            }
        }
    }

    private func reportContent(minWidth: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            hero
            telemetryGrid
            argumentChain
            stanceSpectrum
            actionChecklist
            supplementaryAnalysis
            reportFooter
        }
        .frame(minWidth: minWidth, alignment: .leading)
    }

    // MARK: - Hero

    private var hero: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                Text("AI 深度解析 · 第 \(record?.version ?? summary?.version ?? 1) 版")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.accentGold)

                Spacer(minLength: 8)

                if summary?.stale == true {
                    Label("基于旧版正文", systemImage: "clock.arrow.circlepath")
                        .font(.system(size: 11))
                        .foregroundStyle(palette.inkMuted)
                }
                if presentation == .running {
                    HStack(spacing: 5) {
                        ProgressView()
                            .controlSize(.mini)
                        Text("新一版生成中")
                            .font(.system(size: 11))
                            .foregroundStyle(palette.inkMuted)
                    }
                }
            }

            Text(article.title ?? "深度报告")
                .font(.system(size: 24, weight: .bold))
                .tracking(-0.4)
                .foregroundStyle(palette.inkPrimary)
                .lineLimit(3)

            articleMeta

            Text(report.executiveSummary)
                .font(.system(size: 15))
                .lineSpacing(5)
                .foregroundStyle(palette.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .background(palette.aiGlowWash)
        .background(palette.accentSoftPill.opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous)
                .strokeBorder(palette.accentBorder, lineWidth: 1)
        }
        .overlay(alignment: .top) {
            LinearGradient(
                colors: [.clear, palette.goldShimmer, .clear],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(height: 1)
            .padding(.horizontal, 24)
        }
        .id(DeepAnalysisSection.summary.id)
    }

    private var articleMeta: some View {
        HStack(spacing: 12) {
            if let source = clean(article.source) {
                Label(source, systemImage: "globe")
            }
            if let author = clean(article.author) {
                Label(author, systemImage: "person")
            }
            if let publishTime = article.publishTime,
               let publishText = dateText(publishTime) {
                Label(publishText, systemImage: "calendar")
            }
        }
        .font(.system(size: 11.5))
        .foregroundStyle(palette.inkMuted)
        .lineLimit(1)
    }

    // MARK: - Telemetry

    private var telemetryGrid: some View {
        HStack(alignment: .top, spacing: 14) {
            aiWritingTelemetry
            evidenceTelemetry
        }
    }

    private var aiWritingTelemetry: some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                Circle()
                    .stroke(palette.hairlineStrong, lineWidth: 4)
                Circle()
                    .trim(
                        from: 0,
                        to: CGFloat(max(0, min(100, report.aiWriting?.score ?? 0))) / 100
                    )
                    .stroke(
                        LinearGradient(
                            colors: [palette.accentGoldDeep, palette.accentGold],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        style: StrokeStyle(lineWidth: 4, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                Text(report.aiWriting.map { "\(max(0, min(100, $0.score)))" } ?? "—")
                    .font(.system(size: 12, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(palette.accentGold)
            }
            .frame(width: 54, height: 54)

            VStack(alignment: .leading, spacing: 4) {
                Text("AI 写作倾向")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.inkSecondary)
                Text(band?.label ?? "暂无判断")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(palette.inkPrimary)
                Text(report.aiWriting?.summary ?? "这份报告生成较早，暂无文章 AI 写作判断。")
                    .font(.system(size: 12))
                    .lineSpacing(2)
                    .foregroundStyle(palette.inkMuted)
                    .lineLimit(3)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(palette.subtleFill)
        .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous)
                .strokeBorder(palette.hairline)
        }
        .id(DeepAnalysisSection.aiWriting.id)
    }

    private var evidenceTelemetry: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(evidence.sourcePercent)%")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.inkPrimary)
                Text("原文可溯源")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.inkSecondary)
                Spacer(minLength: 0)
                Text("\(evidence.source) 条有据 · \(evidence.inference) 条推测")
                    .font(.system(size: 10.5))
                    .foregroundStyle(palette.inkMuted)
            }

            HStack(spacing: 3) {
                ForEach(0..<10, id: \.self) { index in
                    Capsule()
                        .fill(
                            index < Int(round(Double(evidence.sourcePercent) / 10))
                                ? palette.accentJade
                                : palette.hairlineStrong
                        )
                        .frame(height: 7)
                        .shadow(
                            color: index < Int(round(Double(evidence.sourcePercent) / 10))
                                ? palette.accentJade.opacity(0.28)
                                : .clear,
                            radius: 3
                        )
                }
            }

            if anchoredFacts.isEmpty {
                Text("报告没有补充可核实的关键信息。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.inkMuted)
            } else {
                HStack(spacing: 6) {
                    ForEach(Array(anchoredFacts.prefix(2).enumerated()), id: \.offset) { _, fact in
                        Text(fact.quoteAnchor ?? "原文")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(palette.accentJade)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(palette.accentJade.opacity(0.09), in: Capsule())
                    }
                    Text("等 \(anchoredFacts.count) 处引用锚点")
                        .font(.system(size: 10.5))
                        .foregroundStyle(palette.inkMuted)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(palette.subtleFill)
        .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous)
                .strokeBorder(palette.hairline)
        }
        .id(DeepAnalysisSection.facts.id)
    }

    private var anchoredFacts: [DeepAnalysisReport.Fact] {
        report.keyFacts.filter {
            $0.basis == "source" && $0.quoteAnchor?.isEmpty == false
        }
    }

    // MARK: - Argument chain

    private var argumentChain: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader(
                "核心论证链",
                hint: "文章怎样一步步推出结论"
            )

            if report.coreArguments.isEmpty {
                placeholderText("报告没有提取出稳定的核心论点。")
            } else {
                VStack(alignment: .leading, spacing: 15) {
                    ForEach(Array(report.coreArguments.enumerated()), id: \.offset) { index, item in
                        HStack(alignment: .top, spacing: 14) {
                            Circle()
                                .fill(palette.accentGold)
                                .frame(width: 9, height: 9)
                                .shadow(color: palette.accentGold.opacity(0.55), radius: 5)
                                .padding(.top, 5)
                                .overlay {
                                    Text("\(index + 1)")
                                        .font(.system(size: 7, weight: .bold))
                                        .foregroundStyle(palette.onAccentGold)
                                }

                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.claim)
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(palette.inkPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(item.evidence)
                                    .font(.system(size: 13))
                                    .lineSpacing(2)
                                    .foregroundStyle(palette.inkSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                if let anchor = clean(item.quoteAnchor) {
                                    Text("原文位置：\(anchor)")
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(palette.inkMuted)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }
                .padding(.leading, 4)
                .background(alignment: .leading) {
                    LinearGradient(
                        colors: [
                            palette.accentGold.opacity(0.55),
                            palette.accentJade.opacity(0.35),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(width: 1)
                    .padding(.vertical, 8)
                    .offset(x: 8)
                }
            }
        }
        .id(DeepAnalysisSection.arguments.id)
    }

    // MARK: - Stance spectrum

    private var stanceSpectrum: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("立场光谱", hint: "同一件事的不同看法")

            VStack(alignment: .leading, spacing: 8) {
                stanceBar
                HStack(spacing: 14) {
                    stanceLegend(color: palette.accentGold, label: "支持", count: stances.support)
                    stanceLegend(color: palette.accentGold.opacity(0.45), label: "有条件", count: stances.conditional)
                    stanceLegend(color: palette.inkMuted, label: "反驳", count: stances.oppose)
                    Spacer(minLength: 0)
                    Text("只统计报告整理出的观点数量")
                        .font(.system(size: 10.5))
                        .foregroundStyle(palette.inkMuted)
                }
            }
            .padding(12)
            .background(palette.subtleFill)
            .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous)
                    .strokeBorder(palette.hairline)
            }

            HStack(alignment: .top, spacing: 14) {
                viewpointsPanel
                risksPanel
            }
        }
    }

    private var stanceBar: some View {
        GeometryReader { proxy in
            HStack(spacing: 2) {
                if stances.total == 0 {
                    Capsule()
                        .fill(palette.hairlineStrong)
                } else {
                    if stances.support > 0 {
                        Rectangle()
                            .fill(palette.accentGold)
                            .frame(width: proxy.size.width * CGFloat(stances.supportPercent) / 100)
                    }
                    if stances.conditional > 0 {
                        Rectangle()
                            .fill(palette.accentGold.opacity(0.45))
                            .frame(width: proxy.size.width * CGFloat(stances.conditionalPercent) / 100)
                    }
                    if stances.oppose > 0 {
                        Rectangle()
                            .fill(palette.inkMuted)
                            .frame(width: proxy.size.width * CGFloat(stances.opposePercent) / 100)
                    }
                }
            }
            .clipShape(Capsule())
        }
        .frame(height: 7)
    }

    private func stanceLegend(color: Color, label: String, count: Int) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text("\(label) \(count)")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(palette.inkMuted)
        }
    }

    private var viewpointsPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("多元观点分布")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.inkSecondary)

            if report.viewpoints.isEmpty {
                placeholderText("报告没有提取到明显的对立观点。")
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(report.viewpoints.enumerated()), id: \.offset) { _, item in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(stanceLabel(item.stance))
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(stanceColor(item.stance))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(stanceColor(item.stance).opacity(0.1), in: Capsule())
                            Text(item.summary)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(palette.inkPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(item.reasoning)
                                .font(.system(size: 11.5))
                                .lineSpacing(2)
                                .foregroundStyle(palette.inkMuted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(14)
        .background(palette.subtleFill)
        .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous)
                .strokeBorder(palette.hairline)
        }
        .id(DeepAnalysisSection.viewpoints.id)
    }

    private var risksPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("风险与边界提醒")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.inkSecondary)

            if report.risks.isEmpty {
                placeholderText("报告没有额外标注风险与局限。")
            } else {
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(Array(report.risks.enumerated()), id: \.offset) { _, risk in
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "exclamationmark.triangle")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(palette.accentGold)
                                .padding(.top, 2)
                            Text(risk)
                                .font(.system(size: 11.5))
                                .lineSpacing(2)
                                .foregroundStyle(palette.inkSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(14)
        .background(palette.subtleFill)
        .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous)
                .strokeBorder(palette.hairline)
        }
        .id(DeepAnalysisSection.risks.id)
    }

    // MARK: - Actions

    private var actionChecklist: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                sectionHeader("可执行清单", hint: "你可以据此做什么")
                Spacer(minLength: 8)
                Button(action: onExportObsidian) {
                    Label("导出到 Obsidian", systemImage: "square.and.arrow.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.accentGold)
                        .padding(.horizontal, 10)
                        .frame(height: 28)
                        .background(palette.accentSoftPill, in: Capsule())
                        .overlay {
                            Capsule().strokeBorder(palette.accentBorder, lineWidth: 1)
                        }
                }
                .buttonStyle(QiankunjiePlainButtonStyle())
                .help("将文章与深度报告导出到 Obsidian")
            }

            if report.actions.isEmpty {
                placeholderText("报告没有给出具体行动建议。")
            } else {
                VStack(spacing: 8) {
                    ForEach(Array(report.actions.enumerated()), id: \.offset) { index, item in
                        Button {
                            if checkedActions.contains(index) {
                                checkedActions.remove(index)
                            } else {
                                checkedActions.insert(index)
                            }
                        } label: {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: checkedActions.contains(index)
                                    ? "checkmark.square.fill"
                                    : "square")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(
                                        checkedActions.contains(index)
                                            ? palette.accentGold
                                            : palette.inkMuted
                                    )
                                    .padding(.top, 1)

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.action)
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .foregroundStyle(palette.inkPrimary)
                                        .strikethrough(checkedActions.contains(index), color: palette.inkMuted)
                                        .multilineTextAlignment(.leading)
                                    Text(item.condition)
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(palette.inkMuted)
                                        .multilineTextAlignment(.leading)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(palette.subtleFill)
                            .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous)
                                    .strokeBorder(palette.hairline)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(QiankunjiePlainButtonStyle())
                        .accessibilityLabel(item.action)
                        .accessibilityValue(checkedActions.contains(index) ? "已完成" : "未完成")
                    }
                }
            }
        }
        .id(DeepAnalysisSection.actions.id)
    }

    // MARK: - Supplementary

    private var supplementaryAnalysis: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionHeader("补充分析", hint: "关键信息、推演路径与继续深挖")

            if !report.reasoningChain.isEmpty {
                detailPanel(title: "推演路径", systemImage: "list.number") {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(report.reasoningChain.enumerated()), id: \.offset) { index, item in
                            HStack(alignment: .top, spacing: 9) {
                                Text("\(index + 1)")
                                    .font(.system(size: 10, weight: .bold))
                                    .monospacedDigit()
                                    .foregroundStyle(palette.accentGold)
                                    .frame(width: 18, height: 18)
                                    .background(palette.accentSoftPill, in: Circle())
                                Text(item)
                                    .font(.system(size: 12.5))
                                    .lineSpacing(2)
                                    .foregroundStyle(palette.inkSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                        }
                    }
                }
                .id(DeepAnalysisSection.reasoning.id)
            }

            if !report.keyFacts.isEmpty {
                detailPanel(title: "关键信息与出处", systemImage: "checkmark.seal") {
                    VStack(alignment: .leading, spacing: 9) {
                        ForEach(Array(report.keyFacts.enumerated()), id: \.offset) { _, fact in
                            HStack(alignment: .top, spacing: 10) {
                                Text(fact.basis == "source" ? "原文" : "推测")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundStyle(
                                        fact.basis == "source"
                                            ? palette.accentJade
                                            : palette.inkMuted
                                    )
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(
                                        (fact.basis == "source"
                                            ? palette.accentJade
                                            : palette.inkMuted).opacity(0.1),
                                        in: Capsule()
                                    )
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(fact.fact)
                                        .font(.system(size: 12.5))
                                        .foregroundStyle(palette.inkPrimary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    if let anchor = clean(fact.quoteAnchor) {
                                        Text(anchor)
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(palette.inkMuted)
                                    }
                                }
                                Spacer(minLength: 0)
                            }
                        }
                    }
                }
                .id("facts-detail")
            }

            if let aiWriting = report.aiWriting, !aiWriting.signals.isEmpty {
                detailPanel(title: "AI 写作判断依据", systemImage: "bubbles.and.sparkles") {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(aiWriting.signals, id: \.label) { signal in
                            HStack(alignment: .top, spacing: 9) {
                                Text(signal.leaningLabel)
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundStyle(
                                        signal.leaning == "ai"
                                            ? palette.accentGold
                                            : palette.inkMuted
                                    )
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(palette.subtleFill, in: Capsule())
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(signal.label)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(palette.inkSecondary)
                                    Text(signal.detail)
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(palette.inkMuted)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 0)
                            }
                        }
                    }
                }
            }

            HStack(alignment: .top, spacing: 14) {
                questionsPanel
                readingPathPanel
            }
        }
    }

    private var questionsPanel: some View {
        detailPanel(title: "延伸问题", systemImage: "questionmark.circle") {
            if report.questions.isEmpty {
                placeholderText("报告没有留下延伸问题。")
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(report.questions.enumerated()), id: \.offset) { _, question in
                        HStack(alignment: .top, spacing: 8) {
                            Circle()
                                .fill(palette.accentGold.opacity(0.75))
                                .frame(width: 4, height: 4)
                                .padding(.top, 6)
                            Text(question)
                                .font(.system(size: 12))
                                .foregroundStyle(palette.inkSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                    }
                }
            }
        }
        .id(DeepAnalysisSection.questions.id)
    }

    private var readingPathPanel: some View {
        detailPanel(title: "阅读路径", systemImage: "map") {
            if report.readingPath.isEmpty {
                placeholderText("报告没有生成阅读路径。")
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(report.readingPath.enumerated()), id: \.offset) { index, step in
                        HStack(alignment: .top, spacing: 8) {
                            Text("\(index + 1)")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(palette.accentJade)
                                .frame(width: 16, height: 16)
                                .background(palette.accentJade.opacity(0.1), in: Circle())
                            Text(step)
                                .font(.system(size: 12))
                                .foregroundStyle(palette.inkSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                    }
                }
            }
        }
        .id(DeepAnalysisSection.readingPath.id)
    }

    private func detailPanel<Content: View>(
        title: String,
        systemImage: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.inkSecondary)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(14)
        .background(palette.subtleFill)
        .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous)
                .strokeBorder(palette.hairline)
        }
    }

    // MARK: - Shared

    private func sectionHeader(_ title: String, hint: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(palette.inkPrimary)
            Text(hint)
                .font(.system(size: 11.5))
                .foregroundStyle(palette.inkMuted)
        }
    }

    private func placeholderText(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(palette.inkMuted)
    }

    private func stanceLabel(_ stance: String) -> String {
        switch stance {
        case "support": "支持"
        case "oppose": "反驳"
        case "conditional": "有条件"
        default: "观点"
        }
    }

    private func stanceColor(_ stance: String) -> Color {
        switch stance {
        case "support": palette.accentGold
        case "oppose": palette.inkMuted
        default: palette.accentGoldDeep
        }
    }

    private func clean(_ value: String?) -> String? {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed?.isEmpty == false ? trimmed : nil
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Text(article.title ?? "深度报告")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(palette.inkPrimary)
                    .lineLimit(3)
                HStack(spacing: 10) {
                    Text("版本 \(record?.version ?? summary?.version ?? 1)")
                    if let generated = dateText(record?.generatedAt ?? summary?.generatedAt) {
                        Text(generated)
                    }
                }
                .font(.system(size: 10.5))
                .foregroundStyle(palette.inkMuted)
            }
            .padding(18)

            Rectangle()
                .fill(palette.hairline)
                .frame(height: 1)

            Text("报告目录")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(palette.inkMuted)
                .padding(.horizontal, 18)
                .padding(.top, 12)

            ScrollView {
                VStack(spacing: 2) {
                    ForEach(toc, id: \.id) { item in
                        Button {
                            activeAnchor = item.id
                            requestedAnchor = item.id
                        } label: {
                            HStack(spacing: 9) {
                                Image(systemName: item.systemImage)
                                    .frame(width: 16)
                                Text(item.title)
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .font(.system(size: 12.5, weight: activeAnchor == item.id ? .semibold : .medium))
                            .foregroundStyle(
                                activeAnchor == item.id
                                    ? palette.accentGold
                                    : palette.inkSecondary
                            )
                            .padding(.horizontal, 10)
                            .frame(height: 30)
                            .background(
                                activeAnchor == item.id
                                    ? palette.accentSoftPill
                                    : Color.clear,
                                in: RoundedRectangle(
                                    cornerRadius: QiankunjieRadius.control,
                                    style: .continuous
                                )
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(QiankunjiePlainButtonStyle())
                    }
                }
                .padding(10)
            }
            .scrollIndicators(.hidden)

            Rectangle()
                .fill(palette.hairline)
                .frame(height: 1)

            VStack(alignment: .leading, spacing: 7) {
                if let model = record?.modelSnapshot, !model.isEmpty {
                    sidebarMeta("模型", model)
                }
                if let total = record?.totalTokens {
                    sidebarMeta("Token", "\(total)")
                }
                if let durationMs = record?.durationMs {
                    sidebarMeta("耗时", durationText(durationMs))
                }
                Text("关键事实请回到原文核对。")
                    .font(.system(size: 10.5))
                    .foregroundStyle(palette.inkMuted)
                    .padding(.top, 2)
            }
            .padding(16)
        }
        .frame(width: 224)
        .background(palette.listBackground)
    }

    private func sidebarMeta(_ label: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .foregroundStyle(palette.inkMuted)
            Spacer(minLength: 4)
            Text(value)
                .foregroundStyle(palette.inkSecondary)
                .lineLimit(1)
        }
        .font(.system(size: 10.5))
    }

    private var reportFooter: some View {
        VStack(alignment: .leading, spacing: 8) {
            Rectangle()
                .fill(palette.hairline)
                .frame(height: 1)
                .padding(.vertical, 6)

            HStack(spacing: 16) {
                if let generated = dateText(record?.generatedAt ?? summary?.generatedAt) {
                    footerMeta("生成于", generated)
                }
                if let model = record?.modelSnapshot, !model.isEmpty {
                    footerMeta("模型", model)
                }
                if let total = record?.totalTokens {
                    footerMeta("Token", "\(total)")
                }
                if let durationMs = record?.durationMs {
                    footerMeta("耗时", durationText(durationMs))
                }
            }
            Text("本报告由 AI 生成，关键事实请回到原文核对。")
                .font(.system(size: 10.5))
                .foregroundStyle(palette.inkMuted)
        }
        .padding(.bottom, 12)
    }

    private func footerMeta(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(palette.inkMuted)
            Text(value)
                .font(.system(size: 10.5))
                .foregroundStyle(palette.inkSecondary)
                .lineLimit(1)
        }
    }

    private func dateText(_ date: Date?) -> String? {
        guard let date else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    private func durationText(_ durationMs: Int) -> String {
        let seconds = max(0, Int((Double(durationMs) / 1000).rounded()))
        if seconds < 60 { return "\(seconds) 秒" }
        return "\(seconds / 60) 分 \(seconds % 60) 秒"
    }
}

struct DeepAnalysisEmptyState: View {
    let summary: DeepAnalysisSummary?
    let offline: Bool
    let onGenerate: () -> Void
    let onRetry: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    private var presentation: DeepAnalysisPresentation {
        DeepAnalysisPresentation.of(summary?.status)
    }

    var body: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 0)

            Image(systemName: systemImage)
                .font(.system(size: 36, weight: .semibold))
                .foregroundStyle(accent)
                .frame(width: 74, height: 74)
                .background(
                    accent.opacity(0.1),
                    in: RoundedRectangle(cornerRadius: QiankunjieRadius.sheet, style: .continuous)
                )

            Text(title)
                .font(.title2.weight(.semibold))

            Text(message)
                .font(.body)
                .foregroundStyle(secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 460)

            if let failureMessage = summary?.errorMessage?.trimmingCharacters(in: .whitespacesAndNewlines),
               !failureMessage.isEmpty,
               presentation == .failed {
                Text(failureMessage)
                    .font(.callout.monospaced())
                    .foregroundStyle(secondary.opacity(0.9))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 520)
                    .padding(12)
                    .background(QiankunjieColors.surface(for: colorScheme))
                    .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous))
            }

            if presentation == .running {
                ProgressView()
                    .controlSize(.regular)
                    .padding(.top, 4)
            }

            if offline {
                Label("当前离线，重新生成需要网络连接。", systemImage: "wifi.slash")
                    .font(.caption)
                    .foregroundStyle(secondary)
            }

            if presentation == .failed || presentation == .completed {
                Button("重新生成", action: onRetry)
                    .buttonStyle(.borderedProminent)
                    .disabled(offline || presentation == .running)
            } else if presentation == .idle {
                Button("生成深度报告", action: onGenerate)
                    .buttonStyle(.borderedProminent)
                    .disabled(offline)
            }

            Spacer(minLength: 0)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var systemImage: String {
        switch presentation {
        case .running: "bubbles.and.sparkles"
        case .failed: "exclamationmark.triangle"
        case .completed: "doc.text.magnifyingglass"
        default: "bubbles.and.sparkles.fill"
        }
    }

    private var title: String {
        switch presentation {
        case .running: "深度报告正在生成"
        case .failed: "深度报告生成失败"
        case .completed: "报告内容暂时不可用"
        default: "还没有深度报告"
        }
    }

    private var message: String {
        switch presentation {
        case .running:
            "AI 正在解析全文。完成后页面会自动刷新，你也可以先返回文章继续阅读。"
        case .failed:
            "可以重新生成一份报告，旧内容不会受影响。"
        case .completed:
            "服务端标记为已生成，但正文没有加载成功。可以重新生成一份报告。"
        default:
            "生成后会在这里呈现核心论点、信息依据、不同观点和行动建议。"
        }
    }

    private var accent: Color {
        QiankunjieColors.accent(for: colorScheme)
    }

    private var secondary: Color {
        QiankunjieColors.onSurfaceVariant(for: colorScheme)
    }
}

struct DeepAnalysisStatusMark: View {
    let summary: DeepAnalysisSummary?

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let marker = DeepAnalysisListMarker.of(summary)

        Group {
            switch marker.kind {
            case .hidden:
                EmptyView()
            case .running:
                ZStack {
                    Circle()
                        .fill(accent.opacity(0.1))
                    ProgressView()
                        .controlSize(.mini)
                        .tint(accent)
                }
                .frame(width: 20, height: 20)
            case .ready:
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "bubbles.and.sparkles.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(accent)
                        .frame(width: 20, height: 20)
                        .background(accent.opacity(0.1), in: Circle())
                    if marker.isStale {
                        Circle()
                            .fill(accent)
                            .frame(width: 5, height: 5)
                            .overlay {
                                Circle()
                                    .strokeBorder(
                                        QiankunjieColors.surface(for: colorScheme),
                                        lineWidth: 1
                                    )
                            }
                    }
                }
            case .failed:
                Image(systemName: "exclamationmark.circle.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(errorColor)
                    .frame(width: 20, height: 20)
                    .background(errorColor.opacity(0.1), in: Circle())
            }
        }
        .help(marker.helpText)
        .accessibilityLabel(marker.helpText)
    }

    private var accent: Color {
        QiankunjieColors.accent(for: colorScheme)
    }

    private var errorColor: Color {
        colorScheme == .dark
            ? QiankunjieColors.darkError
            : QiankunjieColors.lightError
    }
}

struct DeepAnalysisAiWritingMeter: View {
    let score: Int

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 7) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    HStack(spacing: 0) {
                        Rectangle()
                            .fill(QiankunjieColors.onSurface(for: colorScheme).opacity(0.32))
                            .frame(width: proxy.size.width * 0.3)
                        Rectangle()
                            .fill(accent.opacity(0.4))
                            .frame(width: proxy.size.width * 0.3)
                        Rectangle()
                            .fill(accent)
                            .frame(width: proxy.size.width * 0.4)
                    }
                    .clipShape(Capsule())

                    Circle()
                        .fill(QiankunjieColors.onSurface(for: colorScheme))
                        .frame(width: 15, height: 15)
                        .overlay {
                            Circle()
                                .strokeBorder(
                                    QiankunjieColors.surface(for: colorScheme),
                                    lineWidth: 2
                                )
                        }
                        .offset(
                            x: max(
                                0,
                                min(
                                    proxy.size.width - 15,
                                    proxy.size.width * CGFloat(max(0, min(100, score))) / 100 - 7.5
                                )
                            )
                        )
                }
            }
            .frame(height: 15)

            HStack {
                Text("更像人工")
                Spacer()
                Text("混合 / 不明显")
                Spacer()
                Text("更像 AI")
            }
            .font(.caption2)
            .foregroundStyle(QiankunjieColors.onSurfaceVariant(for: colorScheme))
        }
    }

    private var accent: Color {
        QiankunjieColors.accent(for: colorScheme)
    }
}

private extension DeepAnalysisReport.AIWritingSignal {
    var leaningLabel: String {
        switch leaning {
        case "ai": "支持 AI"
        case "human": "支持人工"
        default: "中性线索"
        }
    }
}
