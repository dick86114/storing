import AppKit
import SwiftUI

/// 交通灯按钮在 48pt 自绘顶栏中的垂直对齐计算。
enum TrafficLightAlignment {
    static let topBarHeight: CGFloat = 48
    static let targetCenterYFromTop: CGFloat = topBarHeight / 2
    static let buttonTypes: [NSWindow.ButtonType] = [
        .closeButton,
        .miniaturizeButton,
        .zoomButton,
    ]

    /// 计算交通灯在父视图坐标系下的 `frame.origin.y`，使按钮垂直中心点落在顶栏中线（`topBarHeight / 2`）。
    static func targetOriginY(
        topBarHeight: CGFloat = topBarHeight,
        superviewHeight: CGFloat,
        buttonHeight: CGFloat,
        isSuperviewFlipped: Bool
    ) -> CGFloat? {
        guard topBarHeight > 0, superviewHeight > 0, buttonHeight > 0 else {
            return nil
        }

        let targetCenterFromTop = topBarHeight / 2
        if isSuperviewFlipped {
            return targetCenterFromTop - buttonHeight / 2
        }
        return superviewHeight - targetCenterFromTop - buttonHeight / 2
    }

    /// 根据父视图坐标系中的 `frame.origin.y` 反推按钮中心点距离顶边的高度。
    static func centerYFromTop(
        originY: CGFloat,
        buttonHeight: CGFloat,
        superviewHeight: CGFloat,
        isSuperviewFlipped: Bool
    ) -> CGFloat {
        if isSuperviewFlipped {
            return originY + buttonHeight / 2
        }
        return superviewHeight - (originY + buttonHeight / 2)
    }
}

/// 持续监听窗口尺寸、缩放、全屏退出、外观切换及标题栏自身重排，
/// 防止 AppKit 在布局刷新后将红黄绿交通灯弹回默认偏上位置。
@MainActor
final class MainWindowTrafficLightController {
    private weak var window: NSWindow?
    nonisolated(unsafe) private var windowObservers: [NSObjectProtocol] = []
    nonisolated(unsafe) private var viewObservers: [NSObjectProtocol] = []
    nonisolated(unsafe) private var appearanceObservation: NSKeyValueObservation?
    private var observedViewIDs: [ObjectIdentifier] = []
    private var isAdjusting = false
    private var isDeferredAlignScheduled = false
    private var needsTrackingAreaRefresh = true

    init(window: NSWindow) {
        self.window = window
        installWindowObservers(for: window)
        refreshButtonObserversIfNeeded()
        alignAndSchedule()
    }

    nonisolated deinit {
        for observer in windowObservers {
            NotificationCenter.default.removeObserver(observer)
        }
        for observer in viewObservers {
            NotificationCenter.default.removeObserver(observer)
        }
        appearanceObservation?.invalidate()
    }

    func alignAndSchedule() {
        alignNow()
        scheduleDeferredAlign()
    }

    func alignNow() {
        guard let window, !window.styleMask.contains(.fullScreen) else { return }
        guard !isAdjusting else { return }

        isAdjusting = true
        refreshButtonObserversIfNeeded()

        var didRepositionAnyButton = false
        for buttonType in TrafficLightAlignment.buttonTypes {
            guard let button = window.standardWindowButton(buttonType) else { continue }
            button.isHidden = false
            guard let superview = button.superview,
                  let targetY = TrafficLightAlignment.targetOriginY(
                      superviewHeight: superview.bounds.height,
                      buttonHeight: button.frame.height,
                      isSuperviewFlipped: superview.isFlipped
                  )
            else { continue }

            if abs(button.frame.origin.y - targetY) > 0.25 {
                button.setFrameOrigin(NSPoint(x: button.frame.origin.x, y: targetY))
                didRepositionAnyButton = true
            }
        }
        isAdjusting = false

        if needsTrackingAreaRefresh,
           window.isVisible,
           let closeButton = window.standardWindowButton(.closeButton),
           closeButton.superview != nil {
            needsTrackingAreaRefresh = false
            // 触发 NSThemeFrame 重建交通灯三联组 hover tracking area，
            // 期间由 frameDidChange 观察者保持按钮在目标 y 坐标。
            closeButton.isHidden = true
            closeButton.isHidden = false
            alignNow()
        } else if didRepositionAnyButton {
            window.contentView?.superview?.updateTrackingAreas()
        }
    }

    private func scheduleDeferredAlign() {
        guard !isDeferredAlignScheduled else { return }
        isDeferredAlignScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isDeferredAlignScheduled = false
            self.alignNow()
        }
    }

    private func installWindowObservers(for window: NSWindow) {
        let center = NotificationCenter.default
        let names: [Notification.Name] = [
            NSWindow.didResizeNotification,
            NSWindow.didEndLiveResizeNotification,
            NSWindow.didExitFullScreenNotification,
            NSWindow.didBecomeKeyNotification,
            NSWindow.didResignKeyNotification,
            NSWindow.didDeminiaturizeNotification,
        ]

        windowObservers = names.map { name in
            center.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    if name == NSWindow.didExitFullScreenNotification {
                        self?.needsTrackingAreaRefresh = true
                    }
                    self?.alignAndSchedule()
                }
            }
        }

        appearanceObservation = window.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
            // KVO 回调跟随属性变更线程，不能假设在主线程；显式切回 MainActor。
            Task { @MainActor [weak self] in
                self?.alignAndSchedule()
            }
        }
    }

    private func refreshButtonObserversIfNeeded() {
        guard let window else { return }

        var trackedViews: [NSView] = TrafficLightAlignment.buttonTypes.compactMap {
            window.standardWindowButton($0)
        }
        if let titlebarView = window.standardWindowButton(.closeButton)?.superview {
            trackedViews.append(titlebarView)
        }

        let currentIDs = trackedViews.map(ObjectIdentifier.init)
        guard currentIDs != observedViewIDs else { return }

        let center = NotificationCenter.default
        for observer in viewObservers {
            center.removeObserver(observer)
        }
        viewObservers.removeAll()
        observedViewIDs = currentIDs

        for view in trackedViews {
            view.postsFrameChangedNotifications = true
            let observer = center.addObserver(
                forName: NSView.frameDidChangeNotification,
                object: view,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.alignAndSchedule()
                }
            }
            viewObservers.append(observer)
        }
    }
}

/// 主窗口身份：菜单栏入口只能复用这一个窗口，不能每次新建窗口或标签页。
@MainActor
enum MainWindowIdentity {
    static let identifier = NSUserInterfaceItemIdentifier("qiankunjie.main-window")
    private static weak var registeredWindow: NSWindow?
    private static let trafficLightControllers = NSMapTable<NSWindow, MainWindowTrafficLightController>.weakToStrongObjects()

    static func configure(_ window: NSWindow) {
        registeredWindow = window
        window.identifier = identifier
        window.tabbingMode = .disallowed
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        window.styleMask.insert([.closable, .miniaturizable, .resizable, .fullSizeContentView])
        window.isMovableByWindowBackground = false

        // 融合顶栏会隐藏原生工具栏，但标准交通灯必须保留在侧栏安全区内并对齐 48pt 顶栏中线。
        for button in TrafficLightAlignment.buttonTypes {
            window.standardWindowButton(button)?.isHidden = false
        }
        alignTrafficLights(in: window)
    }

    static func alignTrafficLights(in window: NSWindow) {
        if let controller = trafficLightControllers.object(forKey: window) {
            controller.alignAndSchedule()
        } else {
            let controller = MainWindowTrafficLightController(window: window)
            trafficLightControllers.setObject(controller, forKey: window)
        }
    }

    static func existingWindow(in windows: [NSWindow]) -> NSWindow? {
        if let registeredWindow {
            return registeredWindow
        }
        return windows.first { $0.identifier == identifier }
    }
}

/// 首次打开主窗口时把窗口放大到默认尺寸。
///
/// SwiftUI 的 `WindowGroup.defaultSize` 在 macOS 上会被内容理想尺寸覆盖，
/// 实测不生效，因此这里在窗口出现时直接用 AppKit 调整一次；
/// 用户之后手动调整的窗口尺寸仍由系统记住，不会每次都被重置。
struct MainWindowSizer: NSViewRepresentable {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func makeNSView(context: Context) -> MainWindowSizerHostView {
        let view = MainWindowSizerHostView(frame: .zero)
        view.onAttachToWindow = { window in
            MainWindowIdentity.configure(window)
            Self.applyIfNeeded(to: window, defaults: defaults)
        }
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            MainWindowIdentity.configure(window)
            Self.applyIfNeeded(to: window, defaults: defaults)
        }
        return view
    }

    func updateNSView(_ nsView: MainWindowSizerHostView, context: Context) {
        guard let window = nsView.window else { return }
        MainWindowIdentity.alignTrafficLights(in: window)
    }

    @MainActor
    static func applyIfNeeded(to window: NSWindow, defaults: UserDefaults) {
        let isApplied = defaults.bool(forKey: MainWindowMetrics.defaultSizeAppliedKey)
        guard MainWindowMetrics.shouldApplyDefaultSize(
            isApplied: isApplied,
            currentFrameSize: window.frame.size
        ) else { return }
        guard let screen = window.screen ?? NSScreen.main else { return }

        defaults.set(true, forKey: MainWindowMetrics.defaultSizeAppliedKey)

        let target = MainWindowMetrics.resolvedSize(forVisibleFrame: screen.visibleFrame.size)
        var frame = window.frame
        frame.size = target
        window.setFrame(frame, display: true)
        window.center()
    }
}

final class MainWindowSizerHostView: NSView {
    var onAttachToWindow: ((NSWindow) -> Void)?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window else { return }
        onAttachToWindow?(window)
    }
}

/// 在隐藏原生标题栏后承载空白处拖窗与双击缩放。
struct MainWindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> MainWindowDragNSView {
        MainWindowDragNSView()
    }

    func updateNSView(_ nsView: MainWindowDragNSView, context: Context) {}
}

final class MainWindowDragNSView: NSView {
    override var mouseDownCanMoveWindow: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            window?.performZoom(nil)
        } else {
            window?.performDrag(with: event)
        }
    }
}
