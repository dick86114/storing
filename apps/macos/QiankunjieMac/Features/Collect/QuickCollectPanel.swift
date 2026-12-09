import AppKit
import QiankunjieAuth
import QiankunjieCollect
import QiankunjieCore
import QiankunjieDesignSystem
import SwiftUI

@MainActor
protocol QuickCollectPresenting: AnyObject {
    var model: CollectModel { get }
    var isPresented: Bool { get }

    func present(from statusBarButton: NSStatusBarButton?)
    func dismiss()
    func toggleFromStatusItem(_ statusBarButton: NSStatusBarButton?)
}

extension QuickCollectPresenting {
    /// 默认实现：按当前可见状态切换。
    func toggleFromStatusItem(_ statusBarButton: NSStatusBarButton?) {
        if isPresented {
            dismiss()
        } else {
            present(from: statusBarButton)
        }
    }
}

@MainActor
final class QuickCollectPanel: NSPanel, QuickCollectPresenting {
    let model: CollectModel
    let authModel: AuthModel?
    let settingsModel: SettingsModel?
    let onAuthenticated: @MainActor () -> Void
    private var onOpenMainWindow: @MainActor () -> Void
    private var onInputFocusChange: @MainActor (Bool) -> Void = { _ in }
    private var outsideClickMonitor: Any?
    private var localClickMonitor: Any?
    private var hostingController: NSHostingController<QuickCollectPanelContent>?
    /// 每次打开递增；淡出动画结束时若已经重新打开，就不能把新面板关掉。
    private var presentationEpoch = 0
    private var isInputFocused = false
    /// 菜单栏图标按下瞬间的面板状态。按钮 action 要等鼠标抬起才触发，
    /// 期间面板可能已经被隐藏，直接读 `isVisible` 会把「收起」误判成「打开」。
    private var statusItemPressStartedVisible: Bool?

    var isPresented: Bool { isVisible }

    /// 无标题栏面板默认不能成为 key window，输入框会拿不到键盘焦点。
    override var canBecomeKey: Bool { true }

    init(
        model: CollectModel,
        authModel: AuthModel? = nil,
        settingsModel: SettingsModel? = nil,
        onAuthenticated: @escaping @MainActor () -> Void = {},
        onOpenMainWindow: @escaping @MainActor () -> Void
    ) {
        self.model = model
        self.authModel = authModel
        self.settingsModel = settingsModel
        self.onAuthenticated = onAuthenticated
        self.onOpenMainWindow = onOpenMainWindow

        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 490, height: 310),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        level = .floating
        isFloatingPanel = true
        // 剪贴板、输入菜单等系统辅助界面可能让本应用短暂失焦；
        // 外部点击由下面的事件监视器统一判定，这里不能抢先隐藏。
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        animationBehavior = .utilityWindow
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        alphaValue = 1
        self.onInputFocusChange = { [weak self] isFocused in
            self?.handleInputFocusChange(isFocused)
        }
        self.onOpenMainWindow = { [weak self] in
            self?.dismiss()
            onOpenMainWindow()
        }
        let hosting = NSHostingController(
            rootView: QuickCollectPanelContent(
                model: model,
                authModel: authModel,
                settingsModel: settingsModel,
                onAuthenticated: onAuthenticated,
                onOpenMainWindow: self.onOpenMainWindow,
                onInputFocusChange: self.onInputFocusChange,
                onFinished: { [weak self] in
                    self?.dismiss()
                }
            )
        )
        hostingController = hosting
        // 通过 contentViewController 合法持有 SwiftUI 控制器，避免只挂 .view 导致控制器释放。
        contentViewController = hosting
    }

    deinit {
        MainActor.assumeIsolated {
            removeOutsideClickMonitor()
        }
    }

    func present(from statusBarButton: NSStatusBarButton?) {
        statusItemPressStartedVisible = nil
        isInputFocused = false
        presentationEpoch += 1
        alphaValue = 1
        // 菜单栏、主窗口「+」与全局快捷键共用同一个居中浮窗，
        // 保持 490pt 紧凑宽度，在可见屏幕内水平与垂直居中。
        if let screen = NSScreen.main ?? NSScreen.screens.first {
            let visibleFrame = screen.visibleFrame
            setFrameOrigin(
                NSPoint(
                    x: visibleFrame.midX - frame.width / 2,
                    y: visibleFrame.midY - frame.height / 2
                )
            )
        }
        orderFrontRegardless()
        installOutsideClickMonitor()
    }

    func dismiss() {
        statusItemPressStartedVisible = nil
        isInputFocused = false
        removeOutsideClickMonitor()
        guard isVisible else { return }
        let dismissEpoch = presentationEpoch
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            animator().alphaValue = 0
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                // 120ms 淡出期间用户可能再次唤起面板，此时不能 orderOut 新面板。
                guard self.presentationEpoch == dismissEpoch else {
                    self.alphaValue = 1
                    return
                }
                self.orderOut(nil)
                self.alphaValue = 1
            }
        }
    }

    func toggleFromStatusItem(_ statusBarButton: NSStatusBarButton?) {
        let wasPresented = statusItemPressStartedVisible ?? isVisible
        statusItemPressStartedVisible = nil
        if wasPresented {
            dismiss()
        } else {
            present(from: statusBarButton)
        }
    }

    /// 输入框当前聚焦时，外部点击会被视为复制、粘贴等输入流程的一部分。
    func handleInputFocusChange(_ isFocused: Bool) {
        isInputFocused = isFocused
    }

    /// 点面板之外立刻隐藏。
    ///
    /// 全局监视器负责其他应用；本应用内的点击用本地监视器处理。
    /// 两种监视器都放过菜单栏图标自身，否则点击图标时会先被关掉，
    /// 按钮 action 再看到面板已隐藏，就变成「关不掉、只会重新弹」。
    /// 面板不再随失去焦点自动隐藏，这样再次点击图标才能走到收起分支。
    private func installOutsideClickMonitor() {
        guard outsideClickMonitor == nil else { return }
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] event in
            guard MainActor.assumeIsolated({ () -> Bool in
                guard let self else { return false }
                return Self.shouldDismissOutsideClick(
                    event,
                    from: self,
                    isInputFocused: self.isInputFocused
                )
            }) else { return }
            Task { @MainActor in
                self?.dismiss()
            }
        }
        localClickMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] event in
            let shouldDismiss = MainActor.assumeIsolated { () -> Bool in
                guard let self else { return false }
                if Self.shouldDismissOutsideClick(
                    event,
                    from: self,
                    isInputFocused: self.isInputFocused
                ) {
                    return true
                }
                self.statusItemPressStartedVisible = self.isPresented
                return false
            }
            if shouldDismiss {
                Task { @MainActor in
                    self?.dismiss()
                }
            }
            return event
        }
    }

    private func removeOutsideClickMonitor() {
        if let outsideClickMonitor {
            NSEvent.removeMonitor(outsideClickMonitor)
            self.outsideClickMonitor = nil
        }
        if let localClickMonitor {
            NSEvent.removeMonitor(localClickMonitor)
            self.localClickMonitor = nil
        }
    }

    /// 判断一次鼠标按下是否表示用户真的想离开快速采集面板。
    ///
    /// 菜单栏图标用于切换面板；AppKit 会把输入菜单、粘贴菜单等放在私有
    /// `NSMenuWindowManagerWindow` 中。这些是输入流程的延续，不能视为外部点击。
    static func shouldDismissOutsideClick(
        _ event: NSEvent,
        from panel: NSWindow? = nil,
        isInputFocused: Bool = false,
        windowClassName: String? = nil
    ) -> Bool {
        if isInputFocused {
            return false
        }
        if let panel, event.window === panel {
            return false
        }
        if isMenuBarClick(event) {
            return false
        }
        let className = windowClassName ?? event.window?.className
        return className != menuWindowClassName
    }

    /// 点击菜单栏区域属于「再点一次图标」，不能当成点了面板外面。
    ///
    /// 本地事件能拿到状态栏窗口；全局事件的 `window` 为空，只能按屏幕位置判断——
    /// 菜单栏位于屏幕 `visibleFrame` 之上。
    static func isMenuBarClick(_ event: NSEvent) -> Bool {
        if event.window?.className == statusBarWindowClassName {
            return true
        }
        // 全局监视器收到的 `locationInWindow` 就是屏幕坐标。
        let location = event.window.map { $0.convertPoint(toScreen: event.locationInWindow) }
            ?? event.locationInWindow
        return NSScreen.screens.contains { screen in
            screen.frame.contains(location) && location.y >= screen.visibleFrame.maxY
        }
    }

    private static let statusBarWindowClassName = "NSStatusBarWindow"
    private static let menuWindowClassName = "NSMenuWindowManagerWindow"
}

@Observable
@MainActor
final class QuickCollectFormState {
    var urlDraft = ""
    var isConfirmed = false
    var confirmedURL = ""

    var trimmedURL: String {
        urlDraft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var canConfirm: Bool {
        !trimmedURL.isEmpty
    }

    var canSubmit: Bool {
        canConfirm
    }

    func readFromPasteboard(_ value: String?) {
        guard let value else { return }
        urlDraft = value
        confirmedURL = trimmedURL
    }

    func confirmSubmission() {
        guard canConfirm else {
            isConfirmed = false
            confirmedURL = ""
            return
        }
        confirmedURL = trimmedURL
        isConfirmed = true
    }

    func editingChanged(_ value: String) {
        urlDraft = value
        confirmedURL = trimmedURL
    }

    func readSystemPasteboard(_ pasteboard: NSPasteboard) {
        readFromPasteboard(pasteboard.string(forType: .string))
    }
}

/// 面板与弹窗共用的主题容器：菜单栏面板不在主窗口环境里，
/// 必须显式同步主题与深浅色，否则会和主窗口脱节。
struct QuickCollectPanelContent: View {
    @Bindable var model: CollectModel
    let authModel: AuthModel?
    let settingsModel: SettingsModel?
    let onAuthenticated: @MainActor () -> Void
    let onOpenMainWindow: @MainActor () -> Void
    let onInputFocusChange: @MainActor (Bool) -> Void
    let onFinished: @MainActor () -> Void

    var body: some View {
        Group {
            if let settingsModel {
                QiankunjieTheme(
                    style: settingsModel.themeStyle,
                    colorScheme: settingsModel.resolvedColorScheme
                ) {
                    card
                        .preferredColorScheme(settingsModel.resolvedColorScheme)
                }
            } else {
                card
            }
        }
    }

    private var card: some View {
        QuickCollectCard(
            model: model,
            authModel: authModel,
            onAuthenticated: onAuthenticated,
            onOpenMainWindow: onOpenMainWindow,
            onInputFocusChange: onInputFocusChange,
            onFinished: onFinished,
            showsBorder: false,
            onClose: onFinished
        )
    }
}

/// 统一快速采集浮窗：主窗口 `+`、菜单栏与全局快捷键共用。
struct QuickCollectCard: View {
    @Bindable var model: CollectModel
    let authModel: AuthModel?
    var onAuthenticated: @MainActor () -> Void = {}
    var onRequestLogin: (@MainActor () -> Void)?
    var onOpenMainWindow: @MainActor () -> Void = {}
    var onInputFocusChange: @MainActor (Bool) -> Void = { _ in }
    var onFinished: @MainActor () -> Void = {}
    /// UI Lab 等固定场景关闭真实剪贴板读取，避免依赖用户数据。
    var readsSystemClipboard = true
    var initialURL = ""
    /// 主窗口蒙层与独立面板共用同一张卡片；蒙层与面板都关闭外边框。
    var showsBorder = true
    /// 传入时在右上角显示统一关闭按钮，并支持 Esc 关闭。
    var onClose: (@MainActor () -> Void)?
    @State private var form = QuickCollectFormState()
    @State private var isLoginPresented = false
    @State private var clipboardLink: String?
    @State private var didDismissClipboardBanner = false
    @State private var localErrorMessage: String?
    @FocusState private var isURLFocused: Bool
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        ZStack {
            GlassSurface(
                role: .chrome,
                cornerRadius: QiankunjieRadius.sheet,
                showsBorder: showsBorder
            ) {
                VStack(alignment: .leading, spacing: 13) {
                    header

                    if model.userID == nil {
                        loginPrompt
                    } else {
                        collectForm
                    }

                    Spacer(minLength: 0)
                }
                .padding(18)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }

            if isLoginPresented, let authModel {
                loginOverlay(authModel: authModel)
            }
        }
        .frame(width: 490, height: 310)
        .focusEffectDisabled()
        .onExitCommand {
            onClose?()
        }
        .task {
            if form.urlDraft.isEmpty, !initialURL.isEmpty {
                form.editingChanged(initialURL)
            }
            refreshClipboardLink()
        }
        .onChange(of: model.userID) {
            refreshClipboardLink()
        }
        .onChange(of: isURLFocused) { _, isFocused in
            onInputFocusChange(isFocused)
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            BrandAssetName.brandLogo.image
                .resizable()
                .scaledToFit()
                .frame(width: 22, height: 22)
                .accessibilityLabel(BrandAssetName.brandLogo.accessibilityLabel)

            Text("乾坤戒 · 收纳入戒")
                .qiankunjieFont(.listTitle)
                .foregroundStyle(palette.inkPrimary)

            Spacer(minLength: 8)

            Text("⌥⌘S")
                .qiankunjieFont(.metaCaption)
                .monospaced()
                .foregroundStyle(palette.inkMuted)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(palette.subtleFill, in: Capsule())

            if let onClose {
                ModalCloseButton(action: onClose)
            }
        }
    }

    private var collectForm: some View {
        VStack(alignment: .leading, spacing: 11) {
            if let clipboardLink, !didDismissClipboardBanner,
               form.trimmedURL != clipboardLink {
                clipboardBanner(clipboardLink)
            }

            urlField

            if let previewURL = validatedDraftURL {
                linkPreview(url: previewURL)
            }

            errorMessage

            HStack(spacing: 10) {
                Button {
                    refreshClipboardLink()
                    if let clipboardLink {
                        form.editingChanged(clipboardLink)
                        isURLFocused = true
                    }
                } label: {
                    Label("剪贴板", systemImage: "doc.on.clipboard")
                        .qiankunjieFont(.metaCaption)
                }
                .buttonStyle(.borderless)
                .foregroundStyle(palette.inkMuted)
                .help("读取剪贴板链接")

                Spacer(minLength: 0)

                Button(action: submit) {
                    HStack(spacing: 6) {
                        if model.isSubmitting {
                            ProgressView()
                                .controlSize(.small)
                                .tint(palette.onAccentGold)
                        }
                        Text(model.isSubmitting ? "正在提交" : "收纳入戒 ↩")
                            .qiankunjieFont(.uiBody)
                            .fontWeight(.semibold)
                    }
                    .foregroundStyle(palette.onAccentGold)
                    .padding(.horizontal, 14)
                    .frame(height: 32)
                    .background(
                        canSubmit ? palette.accentGold : palette.accentGold.opacity(0.4),
                        in: RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(QiankunjiePlainButtonStyle())
                .disabled(!canSubmit)
                .help("提交采集（回车）")
            }
        }
    }

    private var urlField: some View {
        HStack(spacing: 9) {
            Image(systemName: "link")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(isURLFocused ? palette.accentGold : palette.inkMuted)
                .frame(width: 15)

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

            if model.isSubmitting {
                Button("取消", action: model.cancelSubmission)
                    .buttonStyle(.borderless)
                    .qiankunjieFont(.metaCaption)
            } else if !form.urlDraft.isEmpty {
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
        }
        .padding(.horizontal, 12)
        .frame(height: 42)
        .background(palette.subtleFill)
        .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous))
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

    private func clipboardBanner(_ link: String) -> some View {
        HStack(spacing: 9) {
            Image(systemName: "sparkles")
                .font(.system(size: 12, weight: .semibold))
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

            Spacer(minLength: 8)

            Text("点击填入")
                .qiankunjieFont(.metaCaption)
                .foregroundStyle(palette.accentGold)

            Button {
                didDismissClipboardBanner = true
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(palette.inkMuted)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("忽略剪贴板链接")
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .background(palette.accentSoftPill.opacity(0.7))
        .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous))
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

    private func linkPreview(url: URL) -> some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                    .fill(palette.aiGlowWash)
                BrandAssetName.qiankunjieMark.image
                    .resizable()
                    .renderingMode(.template)
                    .aspectRatio(contentMode: .fit)
                    .padding(9)
                    .foregroundStyle(palette.accentGold)
            }
            .frame(width: 42, height: 42)
            .overlay {
                RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                    .strokeBorder(palette.accentBorder.opacity(0.6))
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(displayHost(for: url.absoluteString) ?? url.absoluteString)
                    .qiankunjieFont(.uiBody)
                    .foregroundStyle(palette.inkPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)

                HStack(spacing: 5) {
                    Circle()
                        .fill(palette.accentJade)
                        .frame(width: 5, height: 5)
                    Text(channelLabel(for: url))
                        .qiankunjieFont(.metaCaption)
                        .foregroundStyle(palette.inkMuted)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(9)
        .background(palette.elevatedSurface.opacity(0.7))
        .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                .strokeBorder(palette.hairline)
        }
    }

    @ViewBuilder
    private var errorMessage: some View {
        if let message = localErrorMessage ?? model.inputErrorMessage ?? model.submitErrorMessage {
            Text(message)
                .qiankunjieFont(.metaCaption)
                .foregroundStyle(palette.semanticError)
                .lineLimit(2)
        }
    }

    private var loginPrompt: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("登录后才能采集网页", systemImage: "person.badge.key")
                .qiankunjieFont(.uiBody)
                .foregroundStyle(palette.inkSecondary)

            Button {
                if authModel != nil {
                    isLoginPresented = true
                } else if let onRequestLogin {
                    onFinished()
                    onRequestLogin()
                }
            } label: {
                Label("登录后继续采集", systemImage: "person.badge.key")
            }
            .buttonStyle(.borderedProminent)
            .tint(palette.accentGold)

            Text("登录成功后会自动提交当前链接。")
                .qiankunjieFont(.metaCaption)
                .foregroundStyle(palette.inkMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func loginOverlay(authModel: AuthModel) -> some View {
        ZStack {
            Rectangle()
                .fill(.black.opacity(0.46))
                .contentShape(Rectangle())
                .onTapGesture { isLoginPresented = false }

            LoginView(
                authModel: authModel,
                onAuthenticated: {
                    if let userID = authModel.user?.id {
                        model.prepareUser(userID: userID)
                    }
                    onAuthenticated()
                    isLoginPresented = false
                    Task { await submitSavedURLIfNeeded() }
                },
                onCancel: { isLoginPresented = false }
            )
            .onTapGesture {}
        }
        .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.sheet, style: .continuous))
        .transition(.opacity)
    }

    private var validatedDraftURL: URL? {
        guard let url = try? CollectUrlValidator.validate(form.trimmedURL) else { return nil }
        return url
    }

    private var canSubmit: Bool {
        validatedDraftURL != nil && !model.isSubmitting
    }

    private func submit() {
        guard let url = validatedDraftURL, !model.isSubmitting else {
            if !form.trimmedURL.isEmpty {
                localErrorMessage = "请输入可公开访问的 HTTP(S) 链接"
            }
            return
        }

        let value = url.absoluteString
        form.confirmSubmission()
        localErrorMessage = nil
        // 提交本身可能等待后台采集完成；这里不阻塞浮窗，立即让面板淡出。
        Task { await model.submit(value) }
        form.editingChanged("")
        onFinished()
    }

    private func submitSavedURLIfNeeded() async {
        guard let url = validatedDraftURL else { return }
        let value = url.absoluteString
        form.editingChanged("")
        await model.submit(value)
    }

    private func refreshClipboardLink() {
        guard readsSystemClipboard, model.userID != nil, !model.isSubmitting else { return }
        guard let value = NSPasteboard.general.string(forType: .string) else { return }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (try? CollectUrlValidator.validate(trimmed)) != nil else { return }
        clipboardLink = trimmed
        didDismissClipboardBanner = false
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
}
