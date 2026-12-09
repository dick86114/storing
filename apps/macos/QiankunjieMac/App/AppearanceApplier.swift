import AppKit
import QiankunjieAuth

/// 把外观偏好同步到 AppKit 应用层。
///
/// `preferredColorScheme` 只能影响托管它的那个窗口，菜单栏快捷收集面板等独立窗口
/// 不会跟随，因此统一设置 `NSApp.appearance`，让整个应用使用同一套外观。
/// `跟随系统` 对应 `nil`，表示撤销强制外观、重新读取系统设置。
@MainActor
enum AppearanceApplier {
    private static var currentPreference: AppearancePreference = .system
    private static var systemAppearanceObservation: NSKeyValueObservation?
    private static var isApplyingAppearance = false

    static func apply(_ preference: AppearancePreference) {
        currentPreference = preference
        installSystemAppearanceObserverIfNeeded()
        applyImmediately(preference)
        guard preference == .system else { return }
        // SwiftUI 会在同一帧里把 preferredColorScheme 落到窗口上，
        // 再等一个渲染周期确认一次，避免窗口残留上一次的强制外观。
        Task { @MainActor in
            applyImmediately(preference)
        }
    }

    private static func installSystemAppearanceObserverIfNeeded() {
        guard systemAppearanceObservation == nil else { return }
        systemAppearanceObservation = NSApplication.shared.observe(
            \.effectiveAppearance,
            options: [.new]
        ) { _, _ in
            // KVO 不保证投递线程；显式切回 MainActor，避免 Swift 6 隔离断言崩溃。
            Task { @MainActor in
                guard currentPreference == .system else { return }
                applyImmediately(.system)
            }
        }
    }

    private static func applyImmediately(_ preference: AppearancePreference) {
        guard !isApplyingAppearance else { return }
        isApplyingAppearance = true
        defer { isApplyingAppearance = false }

        let application = NSApplication.shared
        let forcedAppearance = preference.appKitAppearance
        application.appearance = forcedAppearance
        // SwiftUI 的 preferredColorScheme 只作用于它托管的窗口，菜单栏面板等
        // 独立窗口需要自己同步。切回跟随系统时，仅把窗口 appearance 清空不会
        // 立即触发部分 SwiftUI 窗口重新解析颜色方案；显式写入当前系统外观可
        // 强制本帧刷新，后续系统外观变化再由通知统一更新。
        let windowAppearance = resolvedWindowAppearance(for: preference, application: application)
        // 菜单栏图标窗口由系统按真实菜单栏外观渲染。显式写入它的 appearance
        // 会把模板图标冻结在写入瞬间的深浅色上；之后系统主题切换、或壁纸使
        // 菜单栏与 App 有效外观不一致时，反色就会失效。这里保留普通窗口的
        // 立即刷新，同时把 NSStatusBarWindow 留给系统管理。
        for window in application.windows where !isStatusBarWindow(window) {
            window.appearance = windowAppearance
            window.contentView?.needsDisplay = true
            window.contentView?.displayIfNeeded()
        }
    }

    private static func isStatusBarWindow(_ window: NSWindow) -> Bool {
        window.className == "NSStatusBarWindow"
    }

    static func resolvedWindowAppearance(
        for preference: AppearancePreference,
        application: NSApplication = .shared
    ) -> NSAppearance? {
        preference.appKitAppearance ?? application.effectiveAppearance
    }
}

extension AppearancePreference {
    /// 映射到 AppKit 外观；`nil` 表示跟随系统。
    var appKitAppearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}
