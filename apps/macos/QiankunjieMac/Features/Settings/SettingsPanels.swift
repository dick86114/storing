import AppKit
import QiankunjieAuth
import QiankunjieCollect
import QiankunjieDesignSystem
import QiankunjieReader
import QiankunjieUpdating
import SwiftUI

/// 通用与快捷键：全局采集入口、微信转发、账号与阅读偏好。
struct GeneralSettingsPanel: View {
    @Bindable var model: SettingsModel
    @Bindable var shortcutSettings: GlobalShortcutSettings
    let menuBarController: MenuBarController?
    let isAuthenticated: Bool
    let onLogin: () -> Void
    @State private var shortcutRegistrationMessage: String?
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        SettingsPage {
            WorkspacePanel(
                title: "采集与快捷键",
                subtitle: "在任意应用里唤起同一个快速采集浮窗。",
                systemImage: "plus.rectangle.on.rectangle"
            ) {
                SettingsRow(
                    title: "启用快捷键",
                    subtitle: "关闭后不响应全局采集、命令面板与阅读快捷键；系统编辑快捷键仍可用。"
                ) {
                    Toggle("启用快捷键", isOn: shortcutEnabledBinding)
                        .toggleStyle(QiankunjieSwitchToggleStyle())
                        .labelsHidden()
                        .accessibilityLabel("启用快捷键")
                }

                SettingsRowDivider()

                SettingsRow(title: "全局采集快捷键", subtitle: "菜单栏与快捷键共享同一套采集浮窗。") {
                    Picker("全局采集快捷键", selection: shortcutSelection) {
                        ForEach(GlobalShortcut.allCases) { shortcut in
                            Text(shortcut.displayName)
                                .tag(shortcut)
                        }
                    }
                    .labelsHidden()
                    .fixedSize()
                    .disabled(!shortcutSettings.isEnabled)
                }

                if !shortcutSettings.isEnabled {
                    Text("快捷键已关闭，可从账号菜单或侧栏入口打开采集与设置。")
                        .qiankunjieFont(.metaCaption)
                        .foregroundStyle(palette.inkMuted)
                }

                if let message = shortcutRegistrationMessage ?? menuBarController?.hotKeyRegistrationMessage {
                    Text(message)
                        .qiankunjieFont(.metaCaption)
                        .foregroundStyle(palette.semanticError)
                }

                SettingsRowDivider()

                SettingsRow(
                    title: "命令与搜索",
                    subtitle: shortcutSettings.isEnabled
                        ? "随时按 ⌘K 打开命令面板。"
                        : "快捷键已关闭，可从列表顶部搜索按钮打开命令面板。"
                ) {
                    Text(shortcutSettings.isEnabled ? "⌘K" : "已关闭")
                        .qiankunjieFont(.metaCaption)
                        .monospaced()
                        .foregroundStyle(palette.inkSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(palette.subtleFill, in: Capsule())
                }
            }

            WorkspacePanel(
                title: "阅读偏好",
                subtitle: "只影响阅读画布，不改变系统字号。",
                systemImage: "text.book.closed"
            ) {
                SettingsRow(title: "阅读区列宽") {
                    QiankunjieSegmentedPicker(
                        options: ReaderMeasurePreference.allCases,
                        selection: measureSelection,
                        label: \.displayName
                    )
                }

                SettingsRowDivider()

                SettingsRow(title: "正文宽度") {
                    QiankunjieSegmentedPicker(
                        options: ReaderContentWidthPreference.allCases,
                        selection: contentWidthSelection,
                        label: \.displayName
                    )
                }
            }

            WorkspacePanel(
                title: "微信转发",
                subtitle: "从微信分享扩展收进乾坤戒。",
                systemImage: "doc.badge.plus"
            ) {
                WeChatShareSettingsView()
            }

            accountPanel
        }
    }

    private var accountPanel: some View {
        WorkspacePanel(
            title: "账号",
            subtitle: isAuthenticated ? "内容与分类偏好跟随当前账号。" : "登录后可同步文章并使用 AI、MCP 等能力。",
            systemImage: "person.crop.circle"
        ) {
            SettingsRow(title: isAuthenticated ? "已登录" : "未登录") {
                if isAuthenticated {
                    Button {
                        model.requestLogout()
                    } label: {
                        if model.isLoggingOut {
                            HStack(spacing: 6) {
                                ProgressView()
                                    .controlSize(.small)
                                Text("正在退出")
                            }
                        } else {
                            Text("退出登录")
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(model.isLoggingOut)
                } else {
                    Button("登录乾坤戒", action: onLogin)
                        .buttonStyle(.borderedProminent)
                }
            }
        }
    }

    private var shortcutEnabledBinding: Binding<Bool> {
        Binding(
            get: { shortcutSettings.isEnabled },
            set: { isEnabled in
                shortcutSettings.setEnabled(isEnabled)
                menuBarController?.setShortcutsEnabled(isEnabled)
            }
        )
    }

    private var shortcutSelection: Binding<GlobalShortcut> {
        Binding(
            get: { shortcutSettings.shortcut },
            set: { newValue in
                if shortcutSettings.select(newValue, register: { shortcut in
                    menuBarController?.updateShortcut(shortcut) ?? true
                }) {
                    shortcutRegistrationMessage = nil
                } else {
                    shortcutRegistrationMessage = shortcutSettings.registrationMessage
                }
            }
        )
    }

    private var measureSelection: Binding<ReaderMeasurePreference> {
        Binding(
            get: { model.readerMeasure },
            set: { model.setReaderMeasure($0) }
        )
    }

    private var contentWidthSelection: Binding<ReaderContentWidthPreference> {
        Binding(
            get: { model.readerContentWidth },
            set: { model.setReaderContentWidth($0) }
        )
    }
}

/// AI 模型与整理：模型配置与 MCP 连接共用同一入口，避免侧栏继续膨胀。
struct AiAndIntegrationSettingsPanel: View {
    let repository: AuthRepository
    let isAuthenticated: Bool
    let onLogin: () -> Void
    @State private var selectedSection: Section = .ai
    @Environment(\.qiankunjiePalette) private var palette

    enum Section: String, CaseIterable, Identifiable {
        case ai
        case mcp

        var id: String { rawValue }

        var title: String {
            switch self {
            case .ai: "AI 模型"
            case .mcp: "我的 MCP"
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                QiankunjieSegmentedPicker(
                    options: Section.allCases,
                    selection: $selectedSection,
                    label: \.title
                )

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 10)

            if isAuthenticated {
                switch selectedSection {
                case .ai:
                    AiSettingsView(repository: repository)
                case .mcp:
                    MCPManagementView(
                        scope: .personal,
                        client: ManagementAPIClient(repository: repository),
                        presentation: .embedded
                    )
                }
            } else {
                SettingsLoginRequiredView(
                    title: selectedSection.title,
                    message: "登录后可以按账号配置模型、自动生成策略与 MCP 连接。",
                    onLogin: onLogin
                )
            }
        }
    }
}

/// 同步与缓存：正文缓存、账号设备与密码安全。
struct SyncAndCacheSettingsPanel: View {
    @Bindable var model: SettingsModel
    let repository: AuthRepository
    let isAuthenticated: Bool
    let onLogin: () -> Void
    let readerArticleCache: any ReaderArticleCaching
    let readerWebCache: ReaderWebCache
    @State private var showsResetPassword = false
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        SettingsPage {
            WorkspacePanel(
                title: "本地缓存",
                subtitle: "文章正文缓存在本机，重复打开无需再次请求。",
                systemImage: "externaldrive"
            ) {
                ReaderArticleCacheSettingsView(
                    cache: readerArticleCache,
                    webCache: readerWebCache
                )
            }

            WorkspacePanel(
                title: "账号与安全",
                subtitle: isAuthenticated ? "登录状态与密码只影响当前账号。" : "登录后可管理设备与密码。",
                systemImage: "lock.shield"
            ) {
                if isAuthenticated {
                    SettingsRow(title: "账号密码", subtitle: "更新后其他设备需要重新登录。") {
                        Button("修改密码") {
                            showsResetPassword = true
                        }
                        .buttonStyle(.bordered)
                    }

                    SettingsRowDivider()

                    SettingsRow(title: "退出当前账号") {
                        Button("退出登录") {
                            model.requestLogout()
                        }
                        .buttonStyle(.bordered)
                        .disabled(model.isLoggingOut)
                    }
                } else {
                    SettingsRow(title: "未登录", subtitle: "登录后可以同步文章与分类。") {
                        Button("登录乾坤戒", action: onLogin)
                            .buttonStyle(.borderedProminent)
                            .tint(palette.accentGold)
                    }
                }
            }
        }
        .sheet(isPresented: $showsResetPassword) {
            ResetPasswordView(client: ManagementAPIClient(repository: repository))
                .frame(width: 760, height: 620)
        }
    }
}

/// 更新与关于：版本、更新源、日志与客户端信息。
struct UpdateAndAboutSettingsPanel: View {
    let updateCheckRequestID: Int
    private let updateService: (any UpdateServicing)?
    private let updateDefaults: UserDefaults
    @Environment(\.qiankunjiePalette) private var palette

    init(
        updateCheckRequestID: Int = 0,
        updateService: (any UpdateServicing)? = nil,
        updateDefaults: UserDefaults = .standard
    ) {
        self.updateCheckRequestID = updateCheckRequestID
        self.updateService = updateService
        self.updateDefaults = updateDefaults
    }

    var body: some View {
        SettingsPage {
            WorkspacePanel(
                title: "应用与更新",
                subtitle: "版本、更新源与更新日志。",
                systemImage: "arrow.triangle.2.circlepath",
                headerAccessory: {
                    GitHubStarButton()
                }
            ) {
                updateContent
            }

            WorkspacePanel(
                title: "关于乾坤戒",
                subtitle: "AI 驱动的个人稍后阅读平台。",
                systemImage: "info.circle"
            ) {
                SettingsRow(title: "当前版本") {
                    Text(QiankunjieMacMetadata.appVersion)
                        .qiankunjieFont(.uiBody)
                        .monospacedDigit()
                }

                SettingsRowDivider()

                SettingsRow(title: "服务环境") {
                    Text("生产环境")
                        .qiankunjieFont(.uiBody)
                        .foregroundStyle(palette.inkSecondary)
                }

                SettingsRowDivider()

                SettingsRow(title: "开源仓库") {
                    Button("GitHub") {
                        NSWorkspace.shared.open(URL(string: "https://github.com/dick86114/storing")!)
                    }
                    .buttonStyle(.link)
                }
            }
        }
    }

    @ViewBuilder
    private var updateContent: some View {
        if let updateService {
            UpdateSettingsView(
                currentVersion: QiankunjieMacMetadata.appVersion,
                service: updateService,
                defaults: updateDefaults,
                updateCheckRequestID: updateCheckRequestID
            )
        } else {
            UpdateSettingsView(updateCheckRequestID: updateCheckRequestID)
        }
    }
}

/// “应用与更新”标题行右侧的 GitHub 快捷入口。
struct GitHubStarButton: View {
    private static let repositoryURL = URL(string: "https://github.com/dick86114/storing")!
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        Button {
            NSWorkspace.shared.open(Self.repositoryURL)
        } label: {
            Label("GitHub", systemImage: "star.fill")
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.small)
        .tint(palette.accentGold)
        .accessibilityLabel("打开 GitHub 仓库并点 Star")
        .help("打开 GitHub 仓库")
    }
}
