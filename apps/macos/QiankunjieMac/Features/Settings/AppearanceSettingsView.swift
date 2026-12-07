import QiankunjieAuth
import QiankunjieDesignSystem
import SwiftUI

/// 设置页「外观与主题」面板：双主题可视化预览、明暗模式与质感点缀。
struct AppearanceThemeSettingsView: View {
    @Bindable var model: SettingsModel
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        SettingsPage {
            VStack(alignment: .leading, spacing: 12) {
                Text("产品风格")
                    .qiankunjieFont(.uiBody)
                    .fontWeight(.semibold)
                    .foregroundStyle(palette.inkPrimary)

                Text("两套主题均完整支持浅色与深色，点击卡片立即切换。")
                    .qiankunjieFont(.metaCaption)
                    .foregroundStyle(palette.inkMuted)

                HStack(alignment: .top, spacing: 12) {
                    ForEach(AppThemeStyle.allCases) { style in
                        ThemePreviewCard(
                            style: style,
                            isSelected: model.themeStyle == style
                        ) {
                            withAnimation(.easeOut(duration: 0.18)) {
                                model.setThemeStyle(style)
                            }
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("外观明暗")
                    .qiankunjieFont(.uiBody)
                    .fontWeight(.semibold)
                    .foregroundStyle(palette.inkPrimary)

                HStack(spacing: 10) {
                    ForEach(AppearancePreference.allCases) { preference in
                        AppearanceModeCard(
                            preference: preference,
                            isSelected: model.appearance == preference
                        ) {
                            withAnimation(.easeOut(duration: 0.18)) {
                                model.setAppearance(preference)
                            }
                        }
                    }
                }
            }

            WorkspacePanel(
                title: "排版与质感点缀",
                subtitle: "只调整文章与列表字号体系，不改变工具栏控件高度。",
                systemImage: "slider.horizontal.3"
            ) {
                SettingsRow(title: "界面字号标尺") {
                    Picker("界面字号标尺", selection: appFontSelection) {
                        ForEach(fontOptions) { preference in
                            Text(preference.displayName)
                                .tag(preference)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }

                SettingsRowDivider()

                SettingsRow(
                    title: "侧栏「今日阅历」进度圆环",
                    subtitle: "在侧栏底部展示今日已读与连续阅读天数。"
                ) {
                    Toggle("", isOn: momentumRingBinding)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }

                SettingsRowDivider()

                SettingsRow(
                    title: "阅读器顶部进度条",
                    subtitle: "在阅读工具栏下方展示正文滚动进度。"
                ) {
                    Toggle("", isOn: readingProgressBinding)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }

                SettingsRowDivider()

                SettingsRow(
                    title: "AI 金箔星盘暗纹与微光",
                    subtitle: "在 AI 洞察提要卡上叠加低透明度星盘纹理。"
                ) {
                    Toggle("", isOn: aiFiligreeBinding)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
            }
        }
    }

    /// 默认只提供计划中的三档；历史上选过「特大」的账号仍会看到第四档以便改回。
    private var fontOptions: [AppFontPreference] {
        AppFontPreference.allCases.filter {
            $0 != .extraLarge || model.appFont == .extraLarge
        }
    }

    private var appFontSelection: Binding<AppFontPreference> {
        Binding(
            get: { model.appFont },
            set: { model.setAppFont($0) }
        )
    }

    private var momentumRingBinding: Binding<Bool> {
        Binding(
            get: { model.showMomentumRing },
            set: { model.setShowMomentumRing($0) }
        )
    }

    private var readingProgressBinding: Binding<Bool> {
        Binding(
            get: { model.showReadingProgressBar },
            set: { model.setShowReadingProgressBar($0) }
        )
    }

    private var aiFiligreeBinding: Binding<Bool> {
        Binding(
            get: { model.showAIGoldFiligree },
            set: { model.setShowAIGoldFiligree($0) }
        )
    }
}

private struct ThemePreviewCard: View {
    let style: AppThemeStyle
    let isSelected: Bool
    let action: () -> Void
    @Environment(\.qiankunjiePalette) private var palette
    @Environment(\.colorScheme) private var colorScheme

    private var darkPalette: ResolvedThemePalette {
        ResolvedThemePalette.resolve(style: style, colorScheme: .dark)
    }

    private var lightPalette: ResolvedThemePalette {
        ResolvedThemePalette.resolve(style: style, colorScheme: .light)
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(style.displayName)
                            .qiankunjieFont(.listTitle)
                            .foregroundStyle(palette.inkPrimary)
                        Text(style.subtitle)
                            .qiankunjieFont(.metaCaption)
                            .foregroundStyle(palette.inkMuted)
                    }

                    Spacer(minLength: 8)

                    Text(isSelected ? "当前使用" : "点击切换")
                        .qiankunjieFont(.metaCaption)
                        .foregroundStyle(
                            isSelected ? palette.accentGold : palette.inkMuted
                        )
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(
                            isSelected ? palette.accentSoftPill : palette.subtleFill,
                            in: Capsule()
                        )
                        .overlay {
                            Capsule()
                                .strokeBorder(
                                    isSelected ? palette.accentBorder : palette.hairline
                                )
                        }
                }

                HStack(spacing: 8) {
                    MiniThreeColumnPreview(
                        palette: darkPalette,
                        label: "深色"
                    )
                    MiniThreeColumnPreview(
                        palette: lightPalette,
                        label: "浅色"
                    )
                }

                HStack(spacing: 6) {
                    colorDot(darkPalette.canvasBackground)
                    colorDot(darkPalette.accentGold)
                    colorDot(darkPalette.accentJade)
                    colorDot(darkPalette.inkPrimary)

                    Spacer(minLength: 8)

                    Text(style == .classicJade ? "松墨青黛 · 澄光玉笺" : "星曜玄黑 · 冷银画廊")
                        .qiankunjieFont(.metaCaption)
                        .foregroundStyle(palette.inkMuted)
                        .lineLimit(1)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                isSelected
                    ? palette.accentSoftPill.opacity(0.55)
                    : palette.elevatedSurface,
                in: RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? palette.accentBorder : palette.hairline,
                        lineWidth: isSelected ? 1.4 : 1
                    )
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityLabel("\(style.displayName)主题")
    }

    private func colorDot(_ color: Color) -> some View {
        Circle()
            .fill(color)
            .frame(width: 11, height: 11)
            .overlay {
                Circle().strokeBorder(palette.hairlineStrong, lineWidth: 0.6)
            }
    }
}

private struct MiniThreeColumnPreview: View {
    let palette: ResolvedThemePalette
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 2) {
                RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                    .fill(palette.sidebarTint)
                    .frame(width: 22)
                    .overlay(alignment: .top) {
                        VStack(spacing: 3) {
                            ForEach(0..<3, id: \.self) { _ in
                                Capsule()
                                    .fill(palette.inkMuted.opacity(0.45))
                                    .frame(width: 12, height: 1.6)
                            }
                        }
                        .padding(.top, 9)
                    }

                RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                    .fill(palette.listBackground)
                    .frame(width: 38)
                    .overlay(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(0..<3, id: \.self) { index in
                                RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                                    .fill(
                                        index == 0
                                            ? palette.accentSoftPill
                                            : palette.subtleFill
                                    )
                                    .frame(height: 10)
                            }
                        }
                        .padding(5)
                    }

                RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                    .fill(palette.canvasBackground)
                    .overlay(alignment: .topLeading) {
                        VStack(alignment: .leading, spacing: 3.5) {
                            Capsule()
                                .fill(palette.inkPrimary.opacity(0.75))
                                .frame(width: 28, height: 2.6)
                            ForEach(0..<4, id: \.self) { _ in
                                Capsule()
                                    .fill(palette.inkMuted.opacity(0.4))
                                    .frame(height: 1.6)
                            }
                            Capsule()
                                .fill(palette.accentGold.opacity(0.8))
                                .frame(width: 20, height: 2)
                        }
                        .padding(6)
                    }
            }
            .frame(height: 62)
            .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.06))
            }

            Text(label)
                .qiankunjieFont(.metaCaption)
                .foregroundStyle(palette.inkMuted)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct AppearanceModeCard: View {
    let preference: AppearancePreference
    let isSelected: Bool
    let action: () -> Void
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        Button(action: action) {
            VStack(spacing: 7) {
                Image(systemName: systemImage)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(isSelected ? palette.accentGold : palette.inkSecondary)

                Text(title)
                    .qiankunjieFont(.metaCaption)
                    .foregroundStyle(isSelected ? palette.inkPrimary : palette.inkSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                isSelected ? palette.accentSoftPill.opacity(0.62) : palette.elevatedSurface,
                in: RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? palette.accentBorder : palette.hairline,
                        lineWidth: isSelected ? 1.3 : 1
                    )
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityLabel(title)
    }

    private var title: String {
        switch preference {
        case .system: "跟随 macOS 系统"
        case .light: "始终浅色"
        case .dark: "始终深色"
        }
    }

    private var systemImage: String {
        switch preference {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max"
        case .dark: "moon"
        }
    }
}
