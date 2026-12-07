import AppKit
import SwiftUI

/// 主窗口身份：菜单栏入口只能复用这一个窗口，不能每次新建窗口或标签页。
@MainActor
enum MainWindowIdentity {
    static let identifier = NSUserInterfaceItemIdentifier("qiankunjie.main-window")
    private static weak var registeredWindow: NSWindow?

    static func configure(_ window: NSWindow) {
        registeredWindow = window
        window.identifier = identifier
        window.tabbingMode = .disallowed
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        window.styleMask.insert([.closable, .miniaturizable, .resizable, .fullSizeContentView])
        window.isMovableByWindowBackground = false

        // 融合顶栏会隐藏原生工具栏，但标准交通灯必须保留在侧栏安全区内。
        for button in [
            NSWindow.ButtonType.closeButton,
            .miniaturizeButton,
            .zoomButton,
        ] {
            window.standardWindowButton(button)?.isHidden = false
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

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            MainWindowIdentity.configure(window)
            Self.applyIfNeeded(to: window, defaults: defaults)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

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
