import AppKit
import QiankunjieAuth

/// 把外观偏好同步到 AppKit 应用层。
///
/// `preferredColorScheme` 只能影响托管它的那个窗口，菜单栏快捷收集面板等独立窗口
/// 不会跟随，因此统一设置 `NSApp.appearance`，让整个应用使用同一套外观。
/// `跟随系统` 对应 `nil`，表示撤销强制外观、重新读取系统设置。
///
/// 注意：写入 `NSApp.appearance` / `NSWindow.appearance` 会同步触发
/// `NSApplication.effectiveAppearance` 的 KVO。KVO 回调必须留在当前调用栈上同步
/// 处理，才能被 `isApplyingAppearance` 重入保护拦住；改为异步 `Task` 会让守卫在
/// 回调返回后就失效，形成「写 appearance → KVO → 再 apply → 再写」的常驻刷新回路。
@MainActor
enum AppearanceApplier {
    private static var currentPreference: AppearancePreference = .system
    private static var systemAppearanceObservation: NSKeyValueObservation?
    private static var isApplyingAppearance = false
    /// 系统外观变化可能由多个窗口连续触发 KVO；同一轮 runloop 只处理一次。
    private static var pendingSystemAppearanceRefresh = false

    static func apply(_ preference: AppearancePreference) {
        currentPreference = preference
        installSystemAppearanceObserverIfNeeded()
        applyImmediately(preference)
        guard preference == .system else { return }
        // SwiftUI 会在同一帧里把 preferredColorScheme 落到窗口上，
        // 再等一个渲染周期确认一次，避免窗口残留上一次的强制外观。
        // `applyImmediately` 只写入有差异的外观，重复调用不会触发新的刷新。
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
            // KVO 可能投递到后台线程。主线程上同步处理，让重入保护覆盖整条
            // 「写入外观 → KVO」调用链；只有后台投递才回主线程，并合并刷新。
            if Thread.isMainThread {
                MainActor.assumeIsolated {
                    handleSystemAppearanceChange()
                }
            } else {
                Task { @MainActor in
                    scheduleSystemAppearanceRefresh()
                }
            }
        }
    }

    private static func handleSystemAppearanceChange() {
        guard currentPreference == .system else { return }
        applyImmediately(.system)
    }

    private static func scheduleSystemAppearanceRefresh() {
        guard currentPreference == .system, !pendingSystemAppearanceRefresh else { return }
        pendingSystemAppearanceRefresh = true
        Task { @MainActor in
            pendingSystemAppearanceRefresh = false
            handleSystemAppearanceChange()
        }
    }

    private static func applyImmediately(_ preference: AppearancePreference) {
        guard !isApplyingAppearance else { return }
        isApplyingAppearance = true
        defer { isApplyingAppearance = false }

        let application = NSApplication.shared
        let forcedAppearance = preference.appKitAppearance
        if !appearancesMatch(application.appearance, forcedAppearance) {
            application.appearance = forcedAppearance
        }

        // SwiftUI 的 preferredColorScheme 只作用于它托管的窗口，菜单栏面板等
        // 独立窗口需要自己同步。切回跟随系统时，仅把窗口 appearance 清空不会
        // 立即触发部分 SwiftUI 窗口重新解析颜色方案；显式写入当前系统外观可
        // 强制本帧刷新，后续系统外观变化再由通知统一更新。
        let windowAppearance = resolvedWindowAppearance(for: preference, application: application)
        for window in application.windows where !isSystemOwnedWindow(window) {
            guard !appearancesMatch(window.appearance, windowAppearance) else { continue }
            window.appearance = windowAppearance
            window.contentView?.needsDisplay = true
            window.contentView?.displayIfNeeded()
        }
    }

    /// 菜单栏图标窗口与菜单窗口都由系统按当前上下文渲染：
    /// - `NSStatusBarWindow` 显式写入外观会冻结模板图标的反色；
    /// - 菜单窗口（NSMenu）是显示期间由 AppKit 临时创建的，外部改写 appearance
    ///   会让背景与文字解析到不同外观，出现白底白字或悬停高亮反复跳动。
    private static func isSystemOwnedWindow(_ window: NSWindow) -> Bool {
        !shouldManageAppearance(forWindowClassName: window.className)
    }

    /// 纯函数：根据窗口类名判断外观是否应交给系统管理。
    /// 状态栏窗口和 NSMenu 临时窗口都不归应用层改写，便于单测覆盖。
    static func shouldManageAppearance(forWindowClassName className: String) -> Bool {
        if className == "NSStatusBarWindow" {
            return false
        }
        return !className.contains("Menu")
    }

    /// 比较两个外观是否指向同一套语义外观。`NSAppearance(named:)` 每次都可能
    /// 返回新对象，不能用实例身份比较，否则会反复写入同一个外观。
    static func appearancesMatch(_ lhs: NSAppearance?, _ rhs: NSAppearance?) -> Bool {
        switch (lhs, rhs) {
        case (nil, nil):
            true
        case let (lhs?, rhs?):
            lhs.name == rhs.name
        default:
            false
        }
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
