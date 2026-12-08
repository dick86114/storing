import Foundation
import QiankunjieCollect

@Observable
@MainActor
final class GlobalShortcutSettings {
    static let storageKey = "quickCollect.globalShortcut"
    static let enabledStorageKey = "quickCollect.shortcutsEnabled"

    private let defaults: UserDefaults
    private(set) var registrationMessage: String?
    var shortcut: GlobalShortcut {
        didSet {
            guard shortcut != oldValue else { return }
            defaults.set(shortcut.rawValue, forKey: Self.storageKey)
        }
    }

    /// 快捷键总开关。关闭后不注册全局采集热键，应用菜单与阅读快捷键也不再响应，
    /// 但系统标准编辑快捷键（复制、粘贴等）保持可用。
    private(set) var isEnabled: Bool

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let storedValue = defaults.string(forKey: Self.storageKey)
        if let shortcut = storedValue.flatMap(GlobalShortcut.init(rawValue:)) {
            self.shortcut = shortcut
        } else {
            if storedValue != nil {
                defaults.removeObject(forKey: Self.storageKey)
            }
            self.shortcut = .default
        }

        if defaults.object(forKey: Self.enabledStorageKey) == nil {
            self.isEnabled = true
        } else {
            self.isEnabled = defaults.bool(forKey: Self.enabledStorageKey)
        }
    }

    /// 持久化快捷键总开关；`apply` 负责同步全局热键注册与撤销。
    func setEnabled(_ isEnabled: Bool) {
        guard isEnabled != self.isEnabled else { return }
        self.isEnabled = isEnabled
        defaults.set(isEnabled, forKey: Self.enabledStorageKey)
        registrationMessage = nil
    }

    func select(_ shortcut: GlobalShortcut) {
        select(shortcut) { _ in true }
    }

    @discardableResult
    func select(
        _ shortcut: GlobalShortcut,
        register: @MainActor (GlobalShortcut) -> Bool
    ) -> Bool {
        guard shortcut != self.shortcut else { return true }

        guard register(shortcut) else {
            registrationMessage = "全局快捷键注册失败，已保留原快捷键。"
            return false
        }

        self.shortcut = shortcut
        defaults.set(shortcut.rawValue, forKey: Self.storageKey)
        registrationMessage = nil
        return true
    }
}
