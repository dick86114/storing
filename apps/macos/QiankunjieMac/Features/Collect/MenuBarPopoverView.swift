import AppKit
import QiankunjieAuth
import QiankunjieCollect
import QiankunjieCore
import QiankunjieDesignSystem
import SwiftUI

/// 菜单栏弹窗的额外动作：菜单项继续复用 `MenuBarActions`，
/// 最近采集与采集历史需要直达主窗口的对应位置。
struct MenuBarPopoverActions {
    let menu: MenuBarActions
    let openArticle: @MainActor (CollectJob) -> Void
    let openFailedJob: @MainActor (CollectJob) -> Void
    let openCollectHistory: @MainActor () -> Void

    @MainActor static let noop = MenuBarPopoverActions(
        menu: .noop,
        openArticle: { _ in },
        openFailedJob: { _ in },
        openCollectHistory: {}
    )
}

/// 从菜单栏图标向下延伸的 4 段式专属面板：
/// 顶部账号/入口 → 核心采集 → 最近采集 → 底部快捷键状态。
struct MenuBarPopoverView: View {
    @Bindable var model: CollectModel
    let authModel: AuthModel?
    let settingsModel: SettingsModel?
    let shortcutSettings: GlobalShortcutSettings?
    @Bindable var state: MenuBarPopoverState
    let actions: MenuBarPopoverActions
    let onAuthenticated: @MainActor () -> Void
    let onDismiss: @MainActor () -> Void
    /// SwiftUI 内容的自然高度；面板据此自适应，并在内容变化时保持箭头锚点。
    let onContentHeightChange: @MainActor (CGFloat) -> Void

    @State private var form = QuickCollectFormState()
    @State private var clipboardLink: String?
    @State private var didDismissClipboard = false
    @State private var localErrorMessage: String?
    @State private var isLoginPresented = false
    @State private var loginUsername = ""
    @State private var loginPassword = ""
    @FocusState private var isURLFocused: Bool
    @FocusState private var loginFocus: LoginField?

    @Environment(\.qiankunjiePalette) private var palette
    @Environment(\.colorScheme) private var inheritedColorScheme

    private enum LoginField: Hashable {
        case username
        case password
    }

    private var resolvedColorScheme: ColorScheme {
        settingsModel?.resolvedColorScheme ?? inheritedColorScheme
    }

    var body: some View {
        QiankunjieTheme(
            style: settingsModel?.themeStyle ?? .classicJade,
            colorScheme: resolvedColorScheme
        ) {
            chrome
                .preferredColorScheme(resolvedColorScheme)
        }
        .frame(width: MenuBarPopoverMetrics.width)
        .fixedSize(horizontal: false, vertical: true)
        .background {
            GeometryReader { proxy in
                Color.clear.preference(
                    key: MenuBarPopoverHeightKey.self,
                    value: proxy.size.height
                )
            }
        }
        .onPreferenceChange(MenuBarPopoverHeightKey.self) { height in
            onContentHeightChange(height)
        }
        .task(id: state.presentationEpoch) {
            await handlePresentation()
        }
        .onChange(of: state.escapeRequest) { _, _ in
            handleEscape()
        }
        .onChange(of: model.userID) { _, newValue in
            if newValue != nil, isLoginPresented {
                withAnimation(.easeOut(duration: 0.16)) {
                    isLoginPresented = false
                }
            }
        }
    }

    private var chrome: some View {
        let shape = MenuBarPopoverShape(arrowCenterX: state.arrowCenterX)
        return VStack(spacing: 0) {
            header
            separator
            if isLoginPresented {
                loginSection
            } else if model.userID == nil {
                guestSection
            } else {
                collectSection
            }
            if model.userID != nil, !isLoginPresented {
                separator
                recentSection
            }
            separator
            footer
        }
        .padding(.top, MenuBarPopoverMetrics.arrowHeight)
        .background {
            ZStack {
                shape.fill(.regularMaterial)
                shape.fill(
                    palette.popoverSurface.opacity(
                        resolvedColorScheme == .dark ? 0.78 : 0.62
                    )
                )
            }
        }
        .overlay {
            shape
                .stroke(palette.hairlineStrong, lineWidth: 0.8)
                .allowsHitTesting(false)
        }
        .clipShape(shape)
        .shadow(
            color: .black.opacity(resolvedColorScheme == .dark ? 0.34 : 0.16),
            radius: 18,
            y: 8
        )
    }

    // MARK: - 1. 顶部栏

    private var header: some View {
        HStack(spacing: 8) {
            BrandAssetName.brandLogo.image
                .resizable()
                .scaledToFit()
                .frame(width: 18, height: 18)
                .accessibilityLabel(BrandAssetName.brandLogo.accessibilityLabel)

            Text("乾坤戒")
                .qiankunjieFont(.listTitle)
                .foregroundStyle(palette.inkPrimary)

            statusPill

            Spacer(minLength: 6)

            iconButton("macwindow", help: "打开主窗口") {
                closeThen(actions.menu.openMainWindow)
            }

            Menu {
                Button("设置") { closeThen(actions.menu.openSettings) }
                Button("检查更新") { closeThen(actions.menu.checkForUpdates) }
                Divider()
                Button("提交问题") { closeThen(actions.menu.reportIssue) }
                Button("关于") { closeThen(actions.menu.about) }
                Divider()
                Button("退出乾坤戒", role: .destructive) { closeThen(actions.menu.quit) }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(palette.inkMuted)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("更多")
            .accessibilityLabel("更多")
        }
        .padding(.horizontal, MenuBarPopoverMetrics.horizontalPadding)
        .frame(height: 40)
    }

    private var statusPill: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(model.userID == nil ? palette.inkMuted : palette.accentJade)
                .frame(width: 5, height: 5)
            Text(accountLabel)
                .lineLimit(1)
        }
        .qiankunjieFont(.metaCaption)
        .foregroundStyle(
            model.userID == nil ? palette.inkMuted : palette.inkSecondary
        )
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .background(palette.subtleFill, in: Capsule())
    }

    private var accountLabel: String {
        if let username = authModel?.user?.username, !username.isEmpty {
            return username
        }
        return model.userID == nil ? "未登录" : "已登录"
    }

    // MARK: - 2. 核心采集区

    private var collectSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            if let clipboardLink, !didDismissClipboard,
               form.trimmedURL != clipboardLink {
                clipboardBanner(clipboardLink)
            }

            urlField

            HStack(spacing: 8) {
                if let message = currentErrorMessage {
                    Text(message)
                        .qiankunjieFont(.metaCaption)
                        .foregroundStyle(palette.semanticError)
                        .lineLimit(2)
                } else if let url = validatedDraftURL {
                    Circle()
                        .fill(palette.accentJade)
                        .frame(width: 5, height: 5)
                    Text(channelLabel(for: url))
                        .qiankunjieFont(.metaCaption)
                        .foregroundStyle(palette.inkMuted)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                submitButton
            }
        }
        .padding(.horizontal, MenuBarPopoverMetrics.horizontalPadding)
        .padding(.vertical, 10)
    }

    private var urlField: some View {
        HStack(spacing: 8) {
            Image(systemName: "link")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(isURLFocused ? palette.accentGold : palette.inkMuted)
                .frame(width: 14)

            TextField(
                "粘贴公开网页链接",
                text: Binding(
                    get: { form.urlDraft },
                    set: { value in
                        form.editingChanged(value)
                        localErrorMessage = nil
                    }
                )
            )
            .textFieldStyle(.plain)
            .qiankunjieFont(.uiBody)
            .focused($isURLFocused)
            .autocorrectionDisabled()
            .disabled(model.isSubmitting)
            .accessibilityLabel("网页链接")
            .onSubmit(submit)

            if !model.isSubmitting, !form.urlDraft.isEmpty {
                Button {
                    form.editingChanged("")
                    isURLFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(palette.inkMuted)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("清除链接")
            }

            Button {
                refreshClipboardLink()
                if let clipboardLink {
                    form.editingChanged(clipboardLink)
                    isURLFocused = true
                }
            } label: {
                Image(systemName: "doc.on.clipboard")
                    .foregroundStyle(palette.inkMuted)
            }
            .buttonStyle(.borderless)
            .help("读取剪贴板链接")
            .accessibilityLabel("读取剪贴板链接")
        }
        .padding(.horizontal, 10)
        .frame(height: 36)
        .background(palette.subtleFill)
        .clipShape(
            RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                .strokeBorder(
                    isURLFocused ? palette.accentBorder : palette.hairlineStrong,
                    lineWidth: isURLFocused ? 1.2 : 1
                )
        }
        .contentShape(Rectangle())
        .onTapGesture { isURLFocused = true }
    }

    private var submitButton: some View {
        Button(action: primaryAction) {
            HStack(spacing: 5) {
                if model.isSubmitting {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(palette.onAccentGold)
                }
                Text(model.isSubmitting ? "取消提交" : "收纳入戒 ↩")
                    .qiankunjieFont(.uiBody)
                    .fontWeight(.semibold)
            }
            .foregroundStyle(palette.onAccentGold)
            .padding(.horizontal, 12)
            .frame(height: 30)
            .background(
                canSubmit || model.isSubmitting
                    ? palette.accentGold
                    : palette.accentGold.opacity(0.4),
                in: RoundedRectangle(
                    cornerRadius: QiankunjieRadius.control,
                    style: .continuous
                )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .disabled(!canSubmit && !model.isSubmitting)
        .help(model.isSubmitting ? "取消本次提交" : "提交采集（回车）")
    }

    private func clipboardBanner(_ link: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "sparkles")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(palette.accentGold)

            VStack(alignment: .leading, spacing: 1) {
                Text("剪贴板里有可采集的链接")
                    .qiankunjieFont(.metaCaption)
                    .foregroundStyle(palette.inkSecondary)
                Text(displayHost(for: link) ?? link)
                    .qiankunjieFont(.metaCaption)
                    .foregroundStyle(palette.inkMuted)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 6)

            Button("填入") {
                form.editingChanged(link)
                isURLFocused = true
            }
            .buttonStyle(.borderless)
            .qiankunjieFont(.metaCaption)
            .foregroundStyle(palette.accentGold)

            Button {
                didDismissClipboard = true
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(palette.inkMuted)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("忽略剪贴板链接")
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(palette.accentSoftPill.opacity(0.7))
        .clipShape(
            RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                .strokeBorder(palette.accentBorder)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            form.editingChanged(link)
            isURLFocused = true
        }
    }

    // MARK: - 游客与登录

    private var guestSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("登录后才能采集网页", systemImage: "person.badge.key")
                .qiankunjieFont(.uiBody)
                .foregroundStyle(palette.inkSecondary)

            Text("复制链接后，从菜单栏即可一键收纳入戒。")
                .qiankunjieFont(.metaCaption)
                .foregroundStyle(palette.inkMuted)

            Button(action: beginLogin) {
                Label("登录", systemImage: "person.badge.key")
                    .qiankunjieFont(.uiBody)
                    .fontWeight(.semibold)
                    .foregroundStyle(palette.onAccentGold)
                    .padding(.horizontal, 14)
                    .frame(height: 30)
                    .background(
                        palette.accentGold,
                        in: RoundedRectangle(
                            cornerRadius: QiankunjieRadius.control,
                            style: .continuous
                        )
                    )
            }
            .buttonStyle(QiankunjiePlainButtonStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, MenuBarPopoverMetrics.horizontalPadding)
        .padding(.vertical, 12)
    }

    private var loginSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Button(action: endLogin) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.inkMuted)
                        .frame(width: 20, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(QiankunjiePlainButtonStyle())
                .help("返回")
                .accessibilityLabel("返回")

                Text("登录乾坤戒")
                    .qiankunjieFont(.listTitle)
                    .foregroundStyle(palette.inkPrimary)

                Spacer(minLength: 0)
            }

            loginField(
                title: "用户名",
                systemImage: "person",
                field: .username,
                isSecure: false,
                text: $loginUsername
            )

            loginField(
                title: "密码",
                systemImage: "lock",
                field: .password,
                isSecure: true,
                text: $loginPassword
            )

            if let error = authModel?.errorMessage {
                Text(error)
                    .qiankunjieFont(.metaCaption)
                    .foregroundStyle(palette.semanticError)
                    .lineLimit(2)
            }

            HStack(spacing: 8) {
                Spacer(minLength: 0)

                Button(action: submitLogin) {
                    HStack(spacing: 5) {
                        if authModel?.isSubmitting == true {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(palette.onAccentGold)
                        }
                        Text(authModel?.isSubmitting == true ? "正在登录" : "登录")
                            .qiankunjieFont(.uiBody)
                            .fontWeight(.semibold)
                    }
                    .foregroundStyle(palette.onAccentGold)
                    .padding(.horizontal, 16)
                    .frame(height: 30)
                    .background(
                        canLogin || authModel?.isSubmitting == true
                            ? palette.accentGold
                            : palette.accentGold.opacity(0.45),
                        in: RoundedRectangle(
                            cornerRadius: QiankunjieRadius.control,
                            style: .continuous
                        )
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(QiankunjiePlainButtonStyle())
                .disabled(!canLogin)
            }
        }
        .padding(.horizontal, MenuBarPopoverMetrics.horizontalPadding)
        .padding(.vertical, 10)
    }

    private func loginField(
        title: String,
        systemImage: String,
        field: LoginField,
        isSecure: Bool,
        text: Binding<String>
    ) -> some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(
                    loginFocus == field ? palette.accentGold : palette.inkMuted
                )
                .frame(width: 14)

            Group {
                if isSecure {
                    SecureField(title, text: text)
                } else {
                    TextField(title, text: text)
                }
            }
            .textFieldStyle(.plain)
            .qiankunjieFont(.uiBody)
            .focused($loginFocus, equals: field)
            .autocorrectionDisabled()
            .onSubmit {
                if field == .username {
                    loginFocus = .password
                } else {
                    submitLogin()
                }
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 32)
        .background(palette.subtleFill)
        .clipShape(
            RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                .strokeBorder(
                    loginFocus == field ? palette.accentBorder : palette.hairlineStrong,
                    lineWidth: loginFocus == field ? 1.2 : 1
                )
        }
        .contentShape(Rectangle())
        .onTapGesture { loginFocus = field }
        .accessibilityLabel(title)
    }

    // MARK: - 3. 最近采集

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text("最近采集")
                    .qiankunjieFont(.labelMedium)
                    .foregroundStyle(palette.inkMuted)

                Spacer(minLength: 4)

                Button("查看全部 →") {
                    closeThen(actions.openCollectHistory)
                }
                .buttonStyle(.borderless)
                .qiankunjieFont(.metaCaption)
                .foregroundStyle(palette.accentGold)
            }

            if model.jobs.isEmpty {
                Text(model.isLoadingJobs ? "正在读取采集记录…" : "还没有采集记录")
                    .qiankunjieFont(.metaCaption)
                    .foregroundStyle(palette.inkMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 5)
            } else {
                ForEach(Array(model.jobs.prefix(3)), id: \.id) { job in
                    jobRow(job)
                }
            }
        }
        .padding(.horizontal, MenuBarPopoverMetrics.horizontalPadding)
        .padding(.vertical, 7)
    }

    private func jobRow(_ job: CollectJob) -> some View {
        HStack(spacing: 7) {
            jobStatusIcon(job)

            VStack(alignment: .leading, spacing: 1) {
                Text(jobTitle(job))
                    .qiankunjieFont(.metaCaption)
                    .foregroundStyle(palette.inkPrimary)
                    .lineLimit(1)

                HStack(spacing: 3) {
                    Text(displayHost(for: job.url) ?? job.url)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    if let date = job.finishedAt ?? job.updatedAt ?? job.createdAt {
                        Text("·")
                        Text(date, style: .relative)
                    }
                }
                .qiankunjieFont(.metaCaption)
                .foregroundStyle(palette.inkMuted)
            }

            Spacer(minLength: 4)

            if job.status == "failed" {
                Button("重试") {
                    Task {
                        await model.retry(jobID: job.id)
                    }
                }
                .buttonStyle(.borderless)
                .qiankunjieFont(.metaCaption)
                .foregroundStyle(palette.accentGold)
                .disabled(model.mutatingJobIDs.contains(job.id))
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture { open(job) }
    }

    @ViewBuilder
    private func jobStatusIcon(_ job: CollectJob) -> some View {
        Group {
            switch job.status {
            case "completed":
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(palette.accentGold)
            case "failed":
                Image(systemName: "exclamationmark.circle.fill")
                    .foregroundStyle(palette.semanticError)
            default:
                ProgressView()
                    .controlSize(.mini)
            }
        }
        .font(.system(size: 12))
        .frame(width: 16, height: 16)
    }

    // MARK: - 4. 底部状态条

    private var footer: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(
                    shortcutSettings?.isEnabled == false
                        ? palette.inkMuted
                        : palette.accentJade
                )
                .frame(width: 5, height: 5)

            Text(shortcutSummary)
                .qiankunjieFont(.metaCaption)
                .foregroundStyle(palette.inkMuted)
                .lineLimit(1)

            Spacer(minLength: 4)

            iconButton("macwindow", help: "打开主窗口") {
                closeThen(actions.menu.openMainWindow)
            }
            iconButton("gearshape", help: "设置") {
                closeThen(actions.menu.openSettings)
            }
        }
        .padding(.horizontal, MenuBarPopoverMetrics.horizontalPadding)
        .frame(height: 30)
    }

    private var shortcutSummary: String {
        if let shortcutSettings {
            return shortcutSettings.isEnabled
                ? "\(shortcutSettings.shortcut.displayName) 全局采集"
                : "全局快捷键已关闭"
        }
        return "\(GlobalShortcut.default.displayName) 全局采集"
    }

    // MARK: - 交互

    private func iconButton(
        _ systemName: String,
        help: String,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(palette.inkMuted)
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .help(help)
        .accessibilityLabel(help)
    }

    private var validatedDraftURL: URL? {
        guard let url = try? CollectUrlValidator.validate(form.trimmedURL) else {
            return nil
        }
        return url
    }

    private var canSubmit: Bool {
        validatedDraftURL != nil && !model.isSubmitting
    }

    private var currentErrorMessage: String? {
        localErrorMessage ?? model.inputErrorMessage ?? model.submitErrorMessage
    }

    private var canLogin: Bool {
        !loginUsername.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !loginPassword.isEmpty
            && authModel?.isSubmitting != true
    }

    private func primaryAction() {
        if model.isSubmitting {
            model.cancelSubmission()
        } else {
            submit()
        }
    }

    private func submit() {
        guard !model.isSubmitting else {
            model.cancelSubmission()
            return
        }
        guard let url = validatedDraftURL else {
            if !form.trimmedURL.isEmpty {
                localErrorMessage = "请输入可公开访问的 HTTP(S) 链接"
            }
            return
        }

        localErrorMessage = nil
        let value = url.absoluteString
        Task {
            await model.submit(value)
            // 失败时原位保留链接与提示；成功才清空并刷新最近动态。
            if model.submitErrorMessage == nil, model.inputErrorMessage == nil {
                form.editingChanged("")
                await model.refreshJobs()
                isURLFocused = true
            }
        }
    }

    private func beginLogin() {
        authModel?.clearError()
        loginUsername = ""
        loginPassword = ""
        withAnimation(.easeOut(duration: 0.16)) {
            isLoginPresented = true
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(80))
            loginFocus = .username
        }
    }

    private func endLogin() {
        authModel?.clearError()
        withAnimation(.easeOut(duration: 0.16)) {
            isLoginPresented = false
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(80))
            isURLFocused = true
        }
    }

    private func submitLogin() {
        guard let authModel, canLogin else { return }
        let username = loginUsername.trimmingCharacters(in: .whitespacesAndNewlines)
        let password = loginPassword
        Task {
            let succeeded = await authModel.login(
                username: username,
                password: password,
                device: MacAuthDeviceProvider().currentDevice
            )
            guard succeeded else { return }

            if let userID = authModel.user?.id {
                model.prepareUser(userID: userID)
            }
            onAuthenticated()
            withAnimation(.easeOut(duration: 0.16)) {
                isLoginPresented = false
            }
            loginPassword = ""
            refreshClipboardLink()
            if form.trimmedURL.isEmpty {
                isURLFocused = true
            } else {
                submit()
            }
        }
    }

    private func handleEscape() {
        if isLoginPresented {
            endLogin()
        } else {
            onDismiss()
        }
    }

    private func handlePresentation() async {
        clipboardLink = nil
        didDismissClipboard = false
        refreshClipboardLink()

        if model.userID != nil {
            await model.refreshJobs()
        }

        try? await Task.sleep(for: .milliseconds(60))
        guard !isLoginPresented, model.userID != nil else { return }
        isURLFocused = true
    }

    private func refreshClipboardLink() {
        guard model.userID != nil, !model.isSubmitting else { return }
        guard let raw = NSPasteboard.general.string(forType: .string) else {
            clipboardLink = nil
            return
        }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (try? CollectUrlValidator.validate(trimmed)) != nil else {
            clipboardLink = nil
            return
        }
        clipboardLink = trimmed
        didDismissClipboard = false
    }

    private func open(_ job: CollectJob) {
        switch job.status {
        case "completed":
            closeThen { actions.openArticle(job) }
        case "failed":
            closeThen { actions.openFailedJob(job) }
        default:
            break
        }
    }

    private func closeThen(_ action: @escaping @MainActor () -> Void) {
        onDismiss()
        action()
    }

    private func displayHost(for link: String) -> String? {
        URL(string: link.trimmingCharacters(in: .whitespacesAndNewlines))?.host
    }

    private func channelLabel(for url: URL) -> String {
        if url.host?.lowercased().contains("mp.weixin.qq.com") == true {
            return "微信专用正文通道"
        }
        return "SingleFile 完整镜像"
    }

    private var separator: some View {
        Rectangle()
            .fill(palette.hairline)
            .frame(height: 1)
    }

    private func jobTitle(_ job: CollectJob) -> String {
        if let title = job.title?.trimmingCharacters(in: .whitespacesAndNewlines),
           !title.isEmpty {
            return title
        }
        return displayHost(for: job.url) ?? "采集任务 #\(job.id)"
    }
}

/// 圆角矩形主体 + 顶部三角箭头，让弹窗与菜单栏图标共享同一套玻璃材质。
struct MenuBarPopoverShape: Shape, Equatable {    var arrowCenterX: CGFloat

    func path(in rect: CGRect) -> Path {
        let arrowHeight = MenuBarPopoverMetrics.arrowHeight
        let body = CGRect(
            x: rect.minX,
            y: rect.minY + arrowHeight,
            width: rect.width,
            height: max(0, rect.height - arrowHeight)
        )
        var path = Path(
            roundedRect: body,
            cornerRadius: MenuBarPopoverMetrics.cornerRadius,
            style: .continuous
        )

        let halfArrow = MenuBarPopoverMetrics.arrowWidth / 2
        let center = min(
            max(arrowCenterX, rect.minX + halfArrow + 2),
            rect.maxX - halfArrow - 2
        )
        var arrow = Path()
        arrow.move(to: CGPoint(x: center, y: rect.minY))
        arrow.addLine(to: CGPoint(x: center + halfArrow, y: body.minY + 1))
        arrow.addLine(to: CGPoint(x: center - halfArrow, y: body.minY + 1))
        arrow.closeSubpath()
        path.addPath(arrow)
        return path
    }
}

private struct MenuBarPopoverHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}
