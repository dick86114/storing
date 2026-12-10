import AppKit

/// 菜单标签的悬停状态决策。
///
/// NSMenu 跟踪期间，AppKit 会围绕子菜单展开/收起重复投递 hover 事件。
/// 只有状态真正变化时才更新 `@State`，避免重复启动 160ms 动画，
/// 也避免在菜单打开时驱动 SwiftUI 重绘导致二级菜单闪烁。
enum MenuHoverPolicy {
    static func nextState(current: Bool, incoming: Bool) -> Bool? {
        incoming == current ? nil : incoming
    }
}

/// 菜单文字与背景的对比度检查。
///
/// 应用层只负责把外观写到 `NSApp.appearance`，菜单窗口交给系统解析；
/// 一旦有人重新给 `NSMenu` 窗口单独写 appearance，文字和背景可能来自
/// 不同外观（典型表现是白底白字）。这里提供纯函数，在测试里用同一套
/// 外观解析系统菜单配色并校验 WCAG 对比度。
enum MenuAppearanceContrast {
    static func contrastRatio(
        foreground: NSColor,
        background: NSColor
    ) -> Double {
        guard
            let foreground = foreground.usingColorSpace(.sRGB),
            let background = background.usingColorSpace(.sRGB)
        else {
            return 1
        }
        let light = luminance(foreground)
        let dark = luminance(background)
        let lighter = max(light, dark)
        let darker = min(light, dark)
        return (lighter + 0.05) / (darker + 0.05)
    }

    /// 系统菜单在当前外观下的文字/背景对比度。
    static func systemMenuContrast(for appearance: NSAppearance) -> Double {
        var ratio = 1.0
        appearance.performAsCurrentDrawingAppearance {
            ratio = contrastRatio(
                foreground: .labelColor,
                background: .controlBackgroundColor
            )
        }
        return ratio
    }

    private static func luminance(_ color: NSColor) -> Double {
        func channel(_ value: CGFloat) -> Double {
            let value = Double(value)
            return value <= 0.03928
                ? value / 12.92
                : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(color.redComponent)
            + 0.7152 * channel(color.greenComponent)
            + 0.0722 * channel(color.blueComponent)
    }
}
