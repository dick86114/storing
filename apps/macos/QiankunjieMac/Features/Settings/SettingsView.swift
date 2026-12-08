import QiankunjieAuth
import QiankunjieDesignSystem
import QiankunjieNetworking
import SwiftUI

struct SettingsView: View {
    @Bindable var model: AppModel
    let menuBarController: MenuBarController?
    let onLogin: () -> Void
    let updateCheckRequestID: Int
    let showsTrafficLightClearance: Bool
    let onShowSidebar: (() -> Void)?
    @State private var selectedTool: SettingsTool = .appearance
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.qiankunjiePalette) private var palette

    init(
        model: AppModel,
        menuBarController: MenuBarController?,
        onLogin: @escaping () -> Void,
        updateCheckRequestID: Int,
        showsTrafficLightClearance: Bool = false,
        onShowSidebar: (() -> Void)? = nil
    ) {
        self.model = model
        self.menuBarController = menuBarController
        self.onLogin = onLogin
        self.updateCheckRequestID = updateCheckRequestID
        self.showsTrafficLightClearance = showsTrafficLightClearance
        self.onShowSidebar = onShowSidebar
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            tabBar
            Divider()

            selectedPanel
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 880, minHeight: 620)
        .background(palette.canvasBackground)
        .onChange(of: model.user?.role) { _, role in
            if selectedTool.isAdminOnly, role != "admin" {
                selectedTool = .appearance
            }
        }
        .onChange(of: model.user?.id) { _, _ in
            if selectedTool.isAdminOnly, model.user?.role != "admin" {
                selectedTool = .appearance
            }
        }
    }

    private var visibleTools: [SettingsTool] {
        SettingsTool.visibleTools(isAdmin: model.user?.role == "admin")
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 14) {
            if let onShowSidebar {
                Button(action: onShowSidebar) {
                    Image(systemName: "sidebar.left")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(palette.inkSecondary)
                        .frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(QiankunjiePlainButtonStyle())
                .frame(height: 48)
                .help("显示侧栏")
                .accessibilityLabel("显示侧栏")
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 7) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(palette.accentGold)
                    Text("设置")
                        .qiankunjieFont(.sectionTitle)
                        .foregroundStyle(palette.inkPrimary)
                }

                Text("集中管理外观、AI 能力、分类、缓存与更新。")
                    .qiankunjieFont(.metaCaption)
                    .foregroundStyle(palette.inkMuted)
            }
            .padding(.top, 13)

            Spacer(minLength: 0)
        }
        .padding(.leading, showsTrafficLightClearance ? 78 : 22)
        .padding(.trailing, 22)
        .padding(.bottom, 12)
        .background(MainWindowDragArea())
    }

    private var tabBar: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(visibleTools) { tool in
                    tabButton(tool)
                }
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 12)
        }
        .scrollIndicators(.hidden)
    }

    private func tabButton(_ tool: SettingsTool) -> some View {
        let isSelected = selectedTool == tool

        return Button {
            withAnimation(.easeOut(duration: 0.16)) {
                selectedTool = tool
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: tool.systemImage)
                    .font(.system(size: 11.5, weight: .medium))
                Text(tool.title)
                    .qiankunjieFont(.metaCaption)
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? palette.accentGold : palette.inkSecondary)
            .padding(.horizontal, 11)
            .frame(height: 30)
            .background(
                isSelected ? palette.accentSoftPill : palette.subtleFill,
                in: RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                    .strokeBorder(
                        isSelected ? palette.accentBorder : Color.clear,
                        lineWidth: 1
                    )
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .help(tool.subtitle)
    }

    @ViewBuilder
    private var selectedPanel: some View {
        switch selectedTool {
        case .appearance:
            AppearanceThemeSettingsView(model: model.settingsModel)
                .frame(maxWidth: 780)
                .frame(maxWidth: .infinity)

        case .general:
            GeneralSettingsPanel(
                model: model.settingsModel,
                shortcutSettings: model.shortcutSettings,
                menuBarController: menuBarController,
                isAuthenticated: model.isAuthenticated,
                onLogin: onLogin
            )
            .frame(maxWidth: 780)
            .frame(maxWidth: .infinity)

        case .aiModel:
            AiAndIntegrationSettingsPanel(
                repository: model.authModel.repository,
                isAuthenticated: model.isAuthenticated,
                onLogin: onLogin
            )

        case .categories:
            if model.isAuthenticated {
                CategoryManagementView(catalog: model.categoryCatalog)
            } else {
                SettingsLoginRequiredView(
                    title: "分类管理",
                    message: "登录后可以管理归档分类、合并规则与排序。",
                    onLogin: onLogin
                )
            }

        case .sync:
            SyncAndCacheSettingsPanel(
                model: model.settingsModel,
                repository: model.authModel.repository,
                isAuthenticated: model.isAuthenticated,
                onLogin: onLogin,
                readerArticleCache: model.readerArticleCache,
                readerWebCache: model.readerWebCache
            )
            .frame(maxWidth: 780)
            .frame(maxWidth: .infinity)

        case .update:
            UpdateAndAboutSettingsPanel(
                updateCheckRequestID: updateCheckRequestID,
                updateDefaults: .standard
            )
            .frame(maxWidth: 780)
            .frame(maxWidth: .infinity)

        case .admin:
            if model.user?.role == "admin" {
                AdminSettingsView(
                    repository: model.authModel.repository,
                    showsHeader: false
                )
            } else {
                SettingsLoginRequiredView(
                    title: "管理员",
                    message: "请使用管理员账号登录后访问系统管理。",
                    onLogin: onLogin
                )
            }
        }
    }
}

struct SettingsLoginRequiredView: View {
    let title: String
    let message: String
    let onLogin: () -> Void
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "lock.rotation")
                .font(.system(size: 30))
                .foregroundStyle(palette.inkMuted)
            VStack(spacing: 6) {
                Text("登录后使用\(title)")
                    .qiankunjieFont(.sectionTitle)
                    .foregroundStyle(palette.inkPrimary)
                Text(message)
                    .qiankunjieFont(.uiBody)
                    .foregroundStyle(palette.inkMuted)
                    .multilineTextAlignment(.center)
            }
            Button("登录乾坤戒", action: onLogin)
                .buttonStyle(.borderedProminent)
                .tint(palette.accentGold)
        }
        .padding(28)
        .frame(maxWidth: 460)
        .background(
            palette.elevatedSurface,
            in: RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous)
                .strokeBorder(palette.hairline)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
