import QiankunjieDesignSystem
import SwiftUI

/// 工作台左侧菜单的一个条目。
/// `ID` 使用 Hashable，方便设置页和管理员页复用同一套左右布局。
struct WorkspaceSidebarItem<ID: Hashable>: Identifiable {
    let id: ID
    let title: String
    let systemImage: String
    var subtitle: String?

    init(id: ID, title: String, systemImage: String, subtitle: String? = nil) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.subtitle = subtitle
    }
}

/// 设置类页面的左侧工作台菜单。
/// 视觉上与分类管理保持一致：表面色卡片、描边、强调色选中态。
struct WorkspaceSidebar<ID: Hashable>: View {
    let sectionTitle: String
    let items: [WorkspaceSidebarItem<ID>]
    @Binding var selection: ID
    var width: CGFloat = 236
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text(sectionTitle)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(palette.inkMuted)
                    .padding(.leading, 2)

                ForEach(items) { item in
                    itemButton(item)
                }
            }
            .padding(16)
        }
        .frame(width: width)
        .background(palette.canvasBackground)
    }

    private func itemButton(_ item: WorkspaceSidebarItem<ID>) -> some View {
        let isSelected = selection == item.id

        return Button {
            selection = item.id
        } label: {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: item.systemImage)
                    .font(.system(size: 13, weight: .medium))
                    .frame(width: 26, height: 26)
                    .background(
                        (isSelected
                            ? palette.accentGold
                            : palette.subtleFill).opacity(isSelected ? 0.18 : 0.6),
                        in: RoundedRectangle(cornerRadius: QiankunjieRadius.control)
                    )
                    .foregroundStyle(
                        isSelected
                            ? palette.accentGold
                            : palette.inkMuted
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.callout.weight(isSelected ? .semibold : .regular))
                        .lineLimit(1)

                    if let subtitle = item.subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(palette.inkMuted)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                isSelected
                    ? palette.accentSoftPill
                    : palette.elevatedSurface,
                in: RoundedRectangle(cornerRadius: QiankunjieRadius.card)
            )
            .overlay {
                RoundedRectangle(cornerRadius: QiankunjieRadius.card)
                    .strokeBorder(
                        isSelected
                            ? palette.accentBorder
                            : palette.hairline
                    )
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// 设置类页面右侧的内容分组卡片。
struct WorkspacePanel<Content: View, HeaderAccessory: View>: View {
    let title: String
    var subtitle: String?
    var systemImage: String?
    @ViewBuilder let headerAccessory: () -> HeaderAccessory
    @ViewBuilder let content: () -> Content
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.qiankunjiePalette) private var palette

    init(
        title: String,
        subtitle: String? = nil,
        systemImage: String? = nil,
        @ViewBuilder headerAccessory: @escaping () -> HeaderAccessory,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.headerAccessory = headerAccessory
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 10) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(palette.accentGold)
                        .frame(width: 24)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(palette.inkPrimary)

                    if let subtitle {
                        Text(subtitle)
                            .font(.callout)
                            .foregroundStyle(palette.inkMuted)
                    }
                }

                Spacer(minLength: 12)
                headerAccessory()
            }

            Divider()
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            palette.elevatedSurface,
            in: RoundedRectangle(cornerRadius: QiankunjieRadius.card)
        )
        .overlay {
            RoundedRectangle(cornerRadius: QiankunjieRadius.card)
                .strokeBorder(palette.hairline)
        }
    }
}

extension WorkspacePanel where HeaderAccessory == EmptyView {
    init(
        title: String,
        subtitle: String? = nil,
        systemImage: String? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(
            title: title,
            subtitle: subtitle,
            systemImage: systemImage,
            headerAccessory: { EmptyView() },
            content: content
        )
    }
}

/// 设置类页面统一的内容容器：整页滚动 + 卡片间距 + 页面留白。
struct SettingsPage<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                content()
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(palette.canvasBackground)
    }
}

/// 设置页统一的一行：左侧标题（可带说明），右侧控件。
struct SettingsRow<Content: View>: View {
    let title: String
    var subtitle: String?
    /// 右侧控件宽度，四个页面统一取值，保证列对齐。
    var controlWidth: CGFloat = 360
    @ViewBuilder let content: () -> Content
    @Environment(\.qiankunjiePalette) private var palette

    init(
        title: String,
        subtitle: String? = nil,
        controlWidth: CGFloat = 360,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.controlWidth = controlWidth
        self.content = content
    }

    var body: some View {
        HStack(alignment: .center, spacing: 18) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .qiankunjieFont(.uiBody)
                    .foregroundStyle(palette.inkPrimary)

                if let subtitle {
                    Text(subtitle)
                        .qiankunjieFont(.metaCaption)
                        .foregroundStyle(palette.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 12)

            content()
                .frame(width: controlWidth, alignment: .trailing)
        }
    }
}

/// 设置页统一的整块内容行：标题与说明在上，控件占满整行。
struct SettingsBlockRow<Content: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder let content: () -> Content
    @Environment(\.qiankunjiePalette) private var palette

    init(
        title: String,
        subtitle: String? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .qiankunjieFont(.uiBody)
                    .foregroundStyle(palette.inkPrimary)

                if let subtitle {
                    Text(subtitle)
                        .qiankunjieFont(.metaCaption)
                        .foregroundStyle(palette.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 设置页统一的行间分隔线。
struct SettingsRowDivider: View {
    var body: some View {
        Divider()
            .padding(.vertical, 2)
    }
}

/// 设置页统一的操作行：右侧对齐的按钮组。
struct SettingsActionsRow<Content: View>: View {
    @ViewBuilder let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        HStack(spacing: 8) {
            Spacer(minLength: 0)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
}

/// 遵循双主题高对比规范的开关样式（尤其确保黛青墨玉深色下开启/关闭态边界清晰）。
struct QiankunjieSwitchToggleStyle: ToggleStyle {
    var showsLabel = false

    func makeBody(configuration: Configuration) -> some View {
        QiankunjieSwitchToggleBody(
            configuration: configuration,
            showsLabel: showsLabel
        )
    }
}

private struct QiankunjieSwitchToggleBody: View {
    let configuration: ToggleStyleConfiguration
    let showsLabel: Bool
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        HStack(spacing: 8) {
            if showsLabel {
                configuration.label
            }

            Button {
                withAnimation(.easeOut(duration: 0.16)) {
                    configuration.isOn.toggle()
                }
            } label: {
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    Capsule(style: .continuous)
                        .fill(trackFill)
                        .overlay {
                            Capsule(style: .continuous)
                                .strokeBorder(trackStroke, lineWidth: 1)
                        }
                        .frame(width: 38, height: 22)

                    Circle()
                        .fill(thumbFill)
                        .frame(width: 18, height: 18)
                        .shadow(color: .black.opacity(0.24), radius: 1.5, y: 1)
                        .padding(2)
                }
                .contentShape(Capsule(style: .continuous))
            }
            .buttonStyle(QiankunjiePlainButtonStyle())
            .opacity(isEnabled ? 1 : 0.55)
            .accessibilityRepresentation {
                Toggle(isOn: configuration.$isOn) {
                    configuration.label
                }
            }
        }
    }

    private var trackFill: Color {
        if configuration.isOn {
            return palette.accentGold
        }
        return colorScheme == .dark
            ? Color.white.opacity(0.18)
            : Color.black.opacity(0.13)
    }

    private var trackStroke: Color {
        if configuration.isOn {
            return palette.accentGoldDeep.opacity(0.42)
        }
        return palette.hairlineStrong
    }

    private var thumbFill: Color {
        configuration.isOn
            ? .white
            : Color.white.opacity(colorScheme == .dark ? 0.85 : 0.98)
    }
}

/// 遵循双主题高对比规范的分段选择器，确保深色模式下选中块与边框清晰可读。
struct QiankunjieSegmentedPicker<Option: Hashable & Identifiable>: View {
    let options: [Option]
    @Binding var selection: Option
    let label: (Option) -> String

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        HStack(spacing: 3) {
            ForEach(options) { option in
                let isSelected = selection == option
                Button {
                    withAnimation(.easeOut(duration: 0.15)) {
                        selection = option
                    }
                } label: {
                    Text(label(option))
                        .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(
                            isSelected
                                ? (colorScheme == .dark ? palette.accentGold : palette.inkPrimary)
                                : palette.inkSecondary
                        )
                        .padding(.horizontal, 12)
                        .frame(height: 24)
                        .background {
                            RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                                .fill(
                                    isSelected
                                        ? (colorScheme == .dark ? palette.accentGold.opacity(0.22) : palette.elevatedSurface)
                                        : Color.clear
                                )
                        }
                        .overlay {
                            if isSelected {
                                RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                                    .strokeBorder(
                                        colorScheme == .dark ? palette.accentGold.opacity(0.58) : palette.accentBorder,
                                        lineWidth: 1
                                    )
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(QiankunjiePlainButtonStyle())
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(
            colorScheme == .dark ? Color.white.opacity(0.06) : palette.subtleFill,
            in: RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                .strokeBorder(palette.hairlineStrong, lineWidth: 1)
        }
        .opacity(isEnabled ? 1 : 0.6)
    }
}
