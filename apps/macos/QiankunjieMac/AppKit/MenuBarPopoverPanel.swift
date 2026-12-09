import AppKit
import QiankunjieAuth
import QiankunjieCollect
import SwiftUI

@MainActor
protocol MenuBarPopoverPresenting: AnyObject {
    var isPresented: Bool { get }

    func present(from statusBarButton: NSStatusBarButton?)
    func dismiss()
    func toggleFromStatusItem(_ statusBarButton: NSStatusBarButton?)
}

extension MenuBarPopoverPresenting {
    func toggleFromStatusItem(_ statusBarButton: NSStatusBarButton?) {
        if isPresented {
            dismiss()
        } else {
            present(from: statusBarButton)
        }
    }
}

/// 菜单栏图标专属弹窗：从图标正下方带箭头延伸，坐标与尺寸与居中的
/// `QuickCollectPanel` 完全解耦，避免两种交互互相干扰。
@MainActor
final class MenuBarPopoverPanel: NSPanel, MenuBarPopoverPresenting {
    let model: CollectModel
    let authModel: AuthModel?
    let settingsModel: SettingsModel?
    let shortcutSettings: GlobalShortcutSettings?
    let onAuthenticated: @MainActor () -> Void
    let actions: MenuBarPopoverActions
    let state = MenuBarPopoverState()

    private var hostingView: NSHostingView<MenuBarPopoverView>!
    private var pendingContentHeight: CGFloat?
    private var isResizeScheduled = false
    private var outsideClickMonitor: Any?
    private var localClickMonitor: Any?
    private var keyMonitor: Any?
    private var resignActiveObserver: NSObjectProtocol?
    private var currentAnchor: MenuBarPopoverAnchor?
    /// 菜单栏图标按下瞬间的可见状态。按钮 action 要等鼠标抬起才触发，
    /// 期间弹窗可能已被外部点击收起，直接读 `isVisible` 会把「收起」误判成「打开」。
    private var statusItemPressStartedVisible: Bool?

    var isPresented: Bool { isVisible }

    /// 无标题栏面板默认不能成为 key window，输入框会拿不到键盘焦点。
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init(
        model: CollectModel,
        authModel: AuthModel? = nil,
        settingsModel: SettingsModel? = nil,
        shortcutSettings: GlobalShortcutSettings? = nil,
        onAuthenticated: @escaping @MainActor () -> Void = {},
        actions: MenuBarPopoverActions
    ) {
        self.model = model
        self.authModel = authModel
        self.settingsModel = settingsModel
        self.shortcutSettings = shortcutSettings
        self.onAuthenticated = onAuthenticated
        self.actions = actions

        super.init(
            contentRect: NSRect(
                x: 0,
                y: 0,
                width: MenuBarPopoverMetrics.width,
                height: 360
            ),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        level = .floating
        isFloatingPanel = true
        // 剪贴板、输入法候选等系统辅助界面可能让本应用短暂失焦；
        // 外部点击由事件监视器统一判定，这里不抢先隐藏。
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        animationBehavior = .utilityWindow
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovableByWindowBackground = false
        contentMinSize = NSSize(width: MenuBarPopoverMetrics.width, height: 140)
        contentMaxSize = NSSize(width: MenuBarPopoverMetrics.width, height: MenuBarPopoverMetrics.maxHeight)

        let rootView = MenuBarPopoverView(
            model: model,
            authModel: authModel,
            settingsModel: settingsModel,
            shortcutSettings: shortcutSettings,
            state: state,
            actions: actions,
            onAuthenticated: onAuthenticated,
            onDismiss: { [weak self] in self?.dismiss() },
            onContentHeightChange: { [weak self] height in
                self?.contentSizeChanged(height)
            }
        )
        let hosting = NSHostingView(rootView: rootView)
        hosting.frame = NSRect(
            x: 0,
            y: 0,
            width: MenuBarPopoverMetrics.width,
            height: 360
        )
        hosting.autoresizingMask = [.width, .height]
        hostingView = hosting
        contentView = hosting
    }

    func present(from statusBarButton: NSStatusBarButton?) {
        statusItemPressStartedVisible = nil
        state.presentationEpoch += 1
        // 上一次收起动画可能还在进行，重新弹出时必须取消残留的淡出状态。
        alphaValue = 1
        currentAnchor = anchorLayout(for: statusBarButton)
        resizeToFitContent()
        if let anchor = currentAnchor {
            state.arrowCenterX = Self.arrowCenterX(
                buttonMidX: anchor.buttonMidX,
                panelOriginX: anchor.originX
            )
        }
        orderFrontRegardless()
        // 非激活面板可以成为 key window；这样后台 `.accessory` 态也能直接 ⌘V / 回车。
        makeKey()
        installOutsideClickMonitor()
        installKeyMonitor()
        // 键盘切走（⌘Tab、点击其它应用）也要像失焦一样收起。
        if resignActiveObserver == nil {
            resignActiveObserver = NotificationCenter.default.addObserver(
                forName: NSApplication.didResignActiveNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.dismiss()
                }
            }
        }
        if model.userID != nil {
            Task { [weak self] in
                await self?.model.refreshJobs()
            }
        }
    }

    func dismiss() {
        statusItemPressStartedVisible = nil
        removeMonitors()
        guard isVisible else { return }
        let dismissEpoch = state.presentationEpoch
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            animator().alphaValue = 0
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                // 动画期间面板可能已重新弹出（presentationEpoch 变化），此时不能把它关掉。
                guard self.state.presentationEpoch == dismissEpoch else {
                    self.alphaValue = 1
                    return
                }
                self.orderOut(nil)
                self.alphaValue = 1
            }
        }
    }

    deinit {
        MainActor.assumeIsolated {
            removeMonitors()
            if let resignActiveObserver {
                NotificationCenter.default.removeObserver(resignActiveObserver)
                self.resignActiveObserver = nil
            }
            NSObject.cancelPreviousPerformRequests(withTarget: self)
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

    /// 点面板之外立刻隐藏；输入框聚焦不再阻止外部点击。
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
                    isComposingText: Self.hasMarkedText(in: self)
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
                return Self.shouldDismissOutsideClick(
                    event,
                    from: self,
                    isComposingText: Self.hasMarkedText(in: self)
                )
            }
            if shouldDismiss {
                Task { @MainActor in
                    self?.dismiss()
                }
                return event
            }
            MainActor.assumeIsolated {
                guard let self, Self.isMenuBarClick(event) else { return }
                self.statusItemPressStartedVisible = self.isPresented
            }
            return event
        }
    }

    private func removeMonitors() {
        if let outsideClickMonitor {
            NSEvent.removeMonitor(outsideClickMonitor)
            self.outsideClickMonitor = nil
        }
        if let localClickMonitor {
            NSEvent.removeMonitor(localClickMonitor)
            self.localClickMonitor = nil
        }
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
        if let resignActiveObserver {
            NotificationCenter.default.removeObserver(resignActiveObserver)
            self.resignActiveObserver = nil
        }
    }

    /// Esc 交给 SwiftUI 决定：登录表单退回引导，普通态收起弹窗。
    /// 中文输入法组词期间不拦截，避免打断候选词选择。
    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let handled = MainActor.assumeIsolated { () -> Bool in
                guard let self, self.isVisible, event.window === self else {
                    return false
                }
                guard event.keyCode == 53 else { return false }
                guard !Self.hasMarkedText(in: self) else { return false }
                self.state.escapeRequest += 1
                return true
            }
            return handled ? nil : event
        }
    }

    private func anchorLayout(for button: NSStatusBarButton?) -> MenuBarPopoverAnchor? {
        let buttonFrame: NSRect
        if let button, let window = button.window {
            buttonFrame = window.convertToScreen(button.convert(button.bounds, to: nil))
        } else if let screen = NSScreen.main {
            buttonFrame = NSRect(
                x: screen.visibleFrame.maxX - 40,
                y: screen.visibleFrame.maxY - 2,
                width: 24,
                height: 24
            )
        } else {
            return nil
        }

        let screen = NSScreen.screens.first {
            $0.frame.contains(NSPoint(x: buttonFrame.midX, y: buttonFrame.midY))
        } ?? NSScreen.main
        guard let visibleFrame = screen?.visibleFrame else { return nil }

        return MenuBarPopoverAnchor(
            buttonMidX: buttonFrame.midX,
            topY: buttonFrame.minY - 2,
            originX: Self.panelOriginX(
                buttonMidX: buttonFrame.midX,
                screenFrame: visibleFrame
            ),
            screenFrame: visibleFrame
        )
    }

    private func resizeToFitContent() {
        guard let anchor = currentAnchor else { return }
        let fittingHeight = hostingView?.fittingSize.height ?? frame.height
        let height = min(
            max(fittingHeight.rounded(.up), 140),
            MenuBarPopoverMetrics.maxHeight
        )
        setContentSize(NSSize(width: MenuBarPopoverMetrics.width, height: height))
        setFrameOrigin(NSPoint(x: anchor.originX, y: anchor.topY - height))
    }

    private func contentSizeChanged(_ height: CGFloat) {
        guard isVisible else { return }
        pendingContentHeight = height
        scheduleResizeIfNeeded()
    }

    /// SwiftUI 在布局过程中更新 preferredContentSize；此时同步改窗口 frame 会
    /// 触发 Auto Layout 递归，必须推迟到当前布局回合之外合并处理。
    private func scheduleResizeIfNeeded() {
        guard !isResizeScheduled else { return }
        isResizeScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isResizeScheduled = false
            self.applyPendingContentHeight()
        }
    }

    private func applyPendingContentHeight() {
        guard
            isVisible,
            let anchor = currentAnchor,
            let rawHeight = pendingContentHeight
        else { return }
        pendingContentHeight = nil

        let height = min(
            max(rawHeight.rounded(.up), 140),
            MenuBarPopoverMetrics.maxHeight
        )
        guard abs(frame.height - height) > 0.5 else { return }
        setContentSize(NSSize(width: MenuBarPopoverMetrics.width, height: height))
        setFrameOrigin(NSPoint(x: anchor.originX, y: anchor.topY - height))
    }

    // MARK: - 布局计算（纯函数，便于测试）

    static func panelOriginX(buttonMidX: CGFloat, screenFrame: NSRect) -> CGFloat {
        let proposed = buttonMidX - MenuBarPopoverMetrics.width / 2
        let minimum = screenFrame.minX + MenuBarPopoverMetrics.edgeMargin
        let maximum = screenFrame.maxX
            - MenuBarPopoverMetrics.width
            - MenuBarPopoverMetrics.edgeMargin
        return min(max(proposed, minimum), max(minimum, maximum))
    }

    static func arrowCenterX(buttonMidX: CGFloat, panelOriginX: CGFloat) -> CGFloat {
        let inset = MenuBarPopoverMetrics.arrowInset
        let raw = buttonMidX - panelOriginX
        return min(max(raw, inset), MenuBarPopoverMetrics.width - inset)
    }

    /// 面板外的点击一律收起；菜单栏图标、系统菜单和输入法候选浮窗除外。
    static func shouldDismissOutsideClick(
        _ event: NSEvent,
        from panel: NSWindow? = nil,
        windowClassName: String? = nil,
        isComposingText: Bool = false
    ) -> Bool {
        if isComposingText {
            return false
        }
        if let panel, event.window === panel {
            return false
        }
        if let panel, event.window?.parent === panel {
            return false
        }
        if isMenuBarClick(event) {
            return false
        }
        let className = windowClassName ?? event.window?.className
        if className == statusBarWindowClassName {
            return false
        }
        if className == menuWindowClassName {
            return false
        }
        if className?.localizedCaseInsensitiveContains("input") == true {
            return false
        }
        return true
    }

    /// 点击菜单栏区域属于「再点一次图标」，不能当成点了面板外面。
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

    static func hasMarkedText(in window: NSWindow) -> Bool {
        if let textView = window.firstResponder as? NSTextView {
            return textView.hasMarkedText()
        }
        if let textField = window.firstResponder as? NSTextField,
           let editor = textField.currentEditor() as? NSTextView {
            return editor.hasMarkedText()
        }
        return false
    }

    private static let statusBarWindowClassName = "NSStatusBarWindow"
    private static let menuWindowClassName = "NSMenuWindowManagerWindow"
}

struct MenuBarPopoverAnchor: Equatable {
    let buttonMidX: CGFloat
    let topY: CGFloat
    let originX: CGFloat
    let screenFrame: NSRect
}

enum MenuBarPopoverMetrics {
    static let width: CGFloat = 356
    static let maxHeight: CGFloat = 460
    static let arrowHeight: CGFloat = 10
    static let arrowInset: CGFloat = 22
    static let arrowWidth: CGFloat = 20
    static let edgeMargin: CGFloat = 8
    static let cornerRadius: CGFloat = 15
    static let horizontalPadding: CGFloat = 14
}

@Observable
@MainActor
final class MenuBarPopoverState {
    /// 每次打开都递增，供视图重新扫描剪贴板、刷新任务并聚焦输入框。
    var presentationEpoch = 0
    /// 菜单栏图标中心相对面板左缘的位置，箭头据此对准图标。
    var arrowCenterX: CGFloat = MenuBarPopoverMetrics.arrowInset
    /// 面板按键监视器收到的 Esc 请求；视图据此决定退回登录前还是关闭弹窗。
    var escapeRequest = 0
}
