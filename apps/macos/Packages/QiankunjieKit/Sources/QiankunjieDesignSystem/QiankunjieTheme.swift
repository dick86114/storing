import Foundation
import SwiftUI

public extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

/// 应用提供的两套正式视觉主题。
///
/// - `classicJade`：黛青墨玉，延续乾坤戒东方书斋底韵。
/// - `obsidianGold`：星曜鎏金，深空玄曜夜黑配香槟鎏金。
public enum AppThemeStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case classicJade
    case obsidianGold

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .classicJade: "黛青墨玉"
        case .obsidianGold: "星曜鎏金"
        }
    }

    public var subtitle: String {
        switch self {
        case .classicJade: "经典升级 · 东方书斋"
        case .obsidianGold: "星海鎏金 · 深空画廊"
        }
    }
}

/// 一套已按 `(AppThemeStyle, ColorScheme)` 解析完成的语义色板。
///
/// 所有视图都应通过 `@Environment(\.qiankunjiePalette)` 读取，不要在页面内
/// 手写十六进制色值。旧静态 API `QiankunjieColors` 仍会桥接到当前活动主题，
/// 以便 Phase 1 在不大规模重写页面的前提下完成双主题底座。
public struct ResolvedThemePalette: Equatable, Sendable {
    public let canvasBackground: Color
    public let listBackground: Color
    public let sidebarTint: Color
    public let elevatedSurface: Color
    public let subtleFill: Color
    public let popoverSurface: Color
    public let inkPrimary: Color
    public let inkSecondary: Color
    public let inkMuted: Color
    public let hairline: Color
    public let hairlineStrong: Color
    public let accentGold: Color
    public let accentGoldDeep: Color
    public let onAccentGold: Color
    public let aiGlowWashStart: Color
    public let aiGlowWashEnd: Color
    public let accentSoftPill: Color
    public let accentBorder: Color
    public let accentJade: Color
    public let semanticError: Color
    public let goldShimmer: Color

    public var aiGlowWash: LinearGradient {
        LinearGradient(
            colors: [aiGlowWashStart, aiGlowWashEnd],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    public static func resolve(
        style: AppThemeStyle,
        colorScheme: ColorScheme
    ) -> ResolvedThemePalette {
        switch (style, colorScheme) {
        case (.classicJade, .dark):
            ResolvedThemePalette(
                canvasBackground: Color(hex: 0x0B1211),
                listBackground: Color(hex: 0x0F1716),
                sidebarTint: Color(hex: 0x0F1816, opacity: 0.84),
                elevatedSurface: Color(hex: 0x162321),
                subtleFill: Color(hex: 0xECFDF5, opacity: 0.045),
                popoverSurface: Color(hex: 0x121D1B, opacity: 0.94),
                inkPrimary: Color(hex: 0xEFECE6),
                inkSecondary: Color(hex: 0xBFCAC5),
                inkMuted: Color(hex: 0x849892),
                hairline: Color(hex: 0xD1FAE5, opacity: 0.08),
                hairlineStrong: Color(hex: 0xD1FAE5, opacity: 0.15),
                accentGold: Color(hex: 0xE8B558),
                accentGoldDeep: Color(hex: 0xC98E32),
                onAccentGold: Color(hex: 0x171206),
                aiGlowWashStart: Color(hex: 0xE8B558, opacity: 0.125),
                aiGlowWashEnd: Color(hex: 0x4FD1B3, opacity: 0.055),
                accentSoftPill: Color(hex: 0xE8B558, opacity: 0.13),
                accentBorder: Color(hex: 0xE8B558, opacity: 0.34),
                accentJade: Color(hex: 0x4FD1B3),
                semanticError: Color(hex: 0xFB7185),
                goldShimmer: Color(hex: 0xE8B558, opacity: 0.55)
            )
        case (.classicJade, .light):
            ResolvedThemePalette(
                canvasBackground: Color(hex: 0xFFFEFC),
                listBackground: Color(hex: 0xF8F6F1),
                sidebarTint: Color(hex: 0xF4F2EC, opacity: 0.86),
                elevatedSurface: Color(hex: 0xFFFFFF),
                subtleFill: Color(hex: 0x1C1917, opacity: 0.042),
                popoverSurface: Color(hex: 0xFFFEFC, opacity: 0.95),
                inkPrimary: Color(hex: 0x17191E),
                inkSecondary: Color(hex: 0x3A3F4A),
                inkMuted: Color(hex: 0x666B76),
                hairline: Color(hex: 0x1C1917, opacity: 0.08),
                hairlineStrong: Color(hex: 0x1C1917, opacity: 0.14),
                accentGold: Color(hex: 0xB86B11),
                accentGoldDeep: Color(hex: 0x925208),
                onAccentGold: Color(hex: 0xFFFFFF),
                aiGlowWashStart: Color(hex: 0xB86B11, opacity: 0.095),
                aiGlowWashEnd: Color(hex: 0xD99B38, opacity: 0.035),
                accentSoftPill: Color(hex: 0xB86B11, opacity: 0.10),
                accentBorder: Color(hex: 0xB86B11, opacity: 0.30),
                accentJade: Color(hex: 0x0F8A6E),
                semanticError: Color(hex: 0xDC2626),
                goldShimmer: Color(hex: 0xB86B11, opacity: 0.45)
            )
        case (.obsidianGold, .dark):
            ResolvedThemePalette(
                canvasBackground: Color(hex: 0x0C0F15),
                listBackground: Color(hex: 0x11141C),
                sidebarTint: Color(hex: 0x11141C, opacity: 0.80),
                elevatedSurface: Color(hex: 0x181D29),
                subtleFill: Color(hex: 0xFFFFFF, opacity: 0.042),
                popoverSurface: Color(hex: 0x151923, opacity: 0.94),
                inkPrimary: Color(hex: 0xF2F4F8),
                inkSecondary: Color(hex: 0xBEC7D5),
                inkMuted: Color(hex: 0x828C9E),
                hairline: Color(hex: 0xFFFFFF, opacity: 0.075),
                hairlineStrong: Color(hex: 0xFFFFFF, opacity: 0.14),
                accentGold: Color(hex: 0xF5C469),
                accentGoldDeep: Color(hex: 0xD99B38),
                onAccentGold: Color(hex: 0x171207),
                aiGlowWashStart: Color(hex: 0xF5C469, opacity: 0.12),
                aiGlowWashEnd: Color(hex: 0xD99B38, opacity: 0.05),
                accentSoftPill: Color(hex: 0xF5C469, opacity: 0.12),
                accentBorder: Color(hex: 0xF5C469, opacity: 0.32),
                accentJade: Color(hex: 0x3EC4A4),
                semanticError: Color(hex: 0xF87171),
                goldShimmer: Color(hex: 0xF5C469, opacity: 0.55)
            )
        case (.obsidianGold, .light):
            ResolvedThemePalette(
                canvasBackground: Color(hex: 0xFFFFFF),
                listBackground: Color(hex: 0xF4F6FA),
                sidebarTint: Color(hex: 0xEEF1F7, opacity: 0.86),
                elevatedSurface: Color(hex: 0xFFFFFF),
                subtleFill: Color(hex: 0x0F141F, opacity: 0.04),
                popoverSurface: Color(hex: 0xFFFFFF, opacity: 0.96),
                inkPrimary: Color(hex: 0x0F141F),
                inkSecondary: Color(hex: 0x333D4E),
                inkMuted: Color(hex: 0x5F6B7E),
                hairline: Color(hex: 0x0F141F, opacity: 0.08),
                hairlineStrong: Color(hex: 0x0F141F, opacity: 0.14),
                accentGold: Color(hex: 0xC27A10),
                accentGoldDeep: Color(hex: 0x9A5E08),
                onAccentGold: Color(hex: 0xFFFFFF),
                aiGlowWashStart: Color(hex: 0xC27A10, opacity: 0.085),
                aiGlowWashEnd: Color(hex: 0x0D9488, opacity: 0.03),
                accentSoftPill: Color(hex: 0xC27A10, opacity: 0.095),
                accentBorder: Color(hex: 0xC27A10, opacity: 0.32),
                accentJade: Color(hex: 0x0D9488),
                semanticError: Color(hex: 0xDC2626),
                goldShimmer: Color(hex: 0xC27A10, opacity: 0.45)
            )
        @unknown default:
            ResolvedThemePalette.resolve(style: style, colorScheme: .light)
        }
    }
}

private struct QiankunjiePaletteEnvironmentKey: EnvironmentKey {
    static let defaultValue = ResolvedThemePalette.resolve(
        style: .classicJade,
        colorScheme: .light
    )
}

private struct QiankunjieThemeStyleEnvironmentKey: EnvironmentKey {
    static let defaultValue = AppThemeStyle.classicJade
}

public extension EnvironmentValues {
    var qiankunjiePalette: ResolvedThemePalette {
        get { self[QiankunjiePaletteEnvironmentKey.self] }
        set { self[QiankunjiePaletteEnvironmentKey.self] = newValue }
    }

    var qiankunjieThemeStyle: AppThemeStyle {
        get { self[QiankunjieThemeStyleEnvironmentKey.self] }
        set { self[QiankunjieThemeStyleEnvironmentKey.self] = newValue }
    }
}

public extension View {
    func qiankunjiePalette(_ palette: ResolvedThemePalette) -> some View {
        environment(\.qiankunjiePalette, palette)
    }
}

public enum QiankunjieRadius {
    /// 按钮、输入框、侧栏导航项、Segmented 内部块、标签微标。
    public static let control: CGFloat = 7
    /// 列表选中行、AI 洞察提要卡、报告仪表卡、诊断步骤卡、主题预览卡。
    public static let card: CGFloat = 11
    /// 列表 56×56 封面缩略图。Phase 2 起新增的专用尺寸，不改变上面的三档语义圆角。
    public static let thumbnail: CGFloat = 9
    /// 窗口容器、命令面板与快速采集浮窗。
    public static let sheet: CGFloat = 15
}

/// 旧的静态色板入口。
///
/// Phase 1 起，函数式入口（`accent(for:)` 等）会读取当前活动主题并桥接到
/// `ResolvedThemePalette`，保证尚未逐页迁移的视图也能跟随双主题切换。
/// 新增代码请直接使用 `@Environment(\.qiankunjiePalette)`。
public enum QiankunjieColors {
    private static let classicLight = ResolvedThemePalette.resolve(
        style: .classicJade,
        colorScheme: .light
    )
    private static let classicDark = ResolvedThemePalette.resolve(
        style: .classicJade,
        colorScheme: .dark
    )

    private static let themeStyleLock = NSLock()
    nonisolated(unsafe) private static var storedThemeStyle = AppThemeStyle.classicJade

    /// 当前活动主题。由 `SettingsModel` 与 `QiankunjieTheme` 在根级同步。
    public static var activeThemeStyle: AppThemeStyle {
        get {
            themeStyleLock.lock()
            defer { themeStyleLock.unlock() }
            return storedThemeStyle
        }
        set {
            themeStyleLock.lock()
            storedThemeStyle = newValue
            themeStyleLock.unlock()
        }
    }

    public static func palette(for colorScheme: ColorScheme) -> ResolvedThemePalette {
        ResolvedThemePalette.resolve(style: activeThemeStyle, colorScheme: colorScheme)
    }

    public static let lightAccent = classicLight.accentGold
    public static let lightOnAccent = classicLight.onAccentGold
    public static let lightAccentContainer = classicLight.accentSoftPill
    public static let lightOnAccentContainer = classicLight.inkPrimary
    public static let lightInk = classicLight.inkPrimary
    public static let lightOnInk = classicLight.canvasBackground
    public static let lightInkContainer = classicLight.elevatedSurface
    public static let lightOnInkContainer = classicLight.inkPrimary
    public static let lightSecondary = classicLight.inkSecondary
    public static let lightSecondaryContainer = classicLight.subtleFill
    public static let lightOnSecondaryContainer = classicLight.inkPrimary
    public static let lightError = classicLight.semanticError
    public static let lightOnError = Color(hex: 0xFFFFFF)
    public static let lightErrorContainer = Color(hex: 0xFEE2E2)
    public static let lightOnErrorContainer = Color(hex: 0x450A0A)
    public static let lightBackground = classicLight.canvasBackground
    public static let lightOnBackground = classicLight.inkPrimary
    public static let lightSurface = classicLight.elevatedSurface
    public static let lightOnSurface = classicLight.inkPrimary
    public static let lightSurfaceVariant = classicLight.listBackground
    public static let lightOnSurfaceVariant = classicLight.inkSecondary
    public static let lightOutline = classicLight.hairlineStrong
    public static let lightOutlineVariant = classicLight.hairline
    public static let lightGlassBackdropStart = classicLight.canvasBackground
    public static let lightGlassBackdropMiddle = classicLight.listBackground
    public static let lightGlassBackdropEnd = classicLight.sidebarTint

    public static let darkAccent = classicDark.accentGold
    public static let darkOnAccent = classicDark.onAccentGold
    public static let darkAccentContainer = classicDark.accentSoftPill
    public static let darkOnAccentContainer = classicDark.inkPrimary
    public static let darkInk = classicDark.inkPrimary
    public static let darkOnInk = classicDark.canvasBackground
    public static let darkInkContainer = classicDark.elevatedSurface
    public static let darkOnInkContainer = classicDark.inkPrimary
    public static let darkSecondary = classicDark.inkSecondary
    public static let darkSecondaryContainer = classicDark.subtleFill
    public static let darkOnSecondaryContainer = classicDark.inkPrimary
    public static let darkError = classicDark.semanticError
    public static let darkOnError = Color(hex: 0x171206)
    public static let darkErrorContainer = Color(hex: 0x3B1D22)
    public static let darkOnErrorContainer = Color(hex: 0xFFE4E6)
    public static let darkBackground = classicDark.canvasBackground
    public static let darkOnBackground = classicDark.inkPrimary
    public static let darkSurface = classicDark.elevatedSurface
    public static let darkOnSurface = classicDark.inkPrimary
    public static let darkSurfaceVariant = classicDark.listBackground
    public static let darkOnSurfaceVariant = classicDark.inkSecondary
    public static let darkOutline = classicDark.hairlineStrong
    public static let darkOutlineVariant = classicDark.hairline

    public static func accent(for colorScheme: ColorScheme) -> Color {
        palette(for: colorScheme).accentGold
    }

    public static func background(for colorScheme: ColorScheme) -> Color {
        palette(for: colorScheme).canvasBackground
    }

    public static func surface(for colorScheme: ColorScheme) -> Color {
        palette(for: colorScheme).elevatedSurface
    }

    public static func surfaceVariant(for colorScheme: ColorScheme) -> Color {
        palette(for: colorScheme).listBackground
    }

    public static func onBackground(for colorScheme: ColorScheme) -> Color {
        palette(for: colorScheme).inkPrimary
    }

    public static func onSurface(for colorScheme: ColorScheme) -> Color {
        palette(for: colorScheme).inkPrimary
    }

    public static func onSurfaceVariant(for colorScheme: ColorScheme) -> Color {
        palette(for: colorScheme).inkSecondary
    }

    public static func outline(for colorScheme: ColorScheme) -> Color {
        palette(for: colorScheme).hairlineStrong
    }
}

public enum QiankunjieFontRole {
    case headlineMedium
    case headlineSmall
    case titleLarge
    case titleMedium
    case bodyLarge
    case bodyMedium
    case labelLarge
    case labelMedium
}

/// 三档界面字号缩放标尺，只缩放文章与列表字号体系。
public enum UIScalePreset: String, CaseIterable, Codable, Identifiable, Sendable {
    case compact
    case standard
    case large

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .compact: "紧凑"
        case .standard: "标准"
        case .large: "舒展"
        }
    }

    public var scale: CGFloat {
        switch self {
        case .compact: 0.92
        case .standard: 1.00
        case .large: 1.10
        }
    }
}

/// macOS 排版语义角色。字号必须严格单调：
/// `displayTitle > sectionTitle > listTitle > uiBody >= metaCaption`。
/// `readerBody` 属于阅读正文，不参与该链。
public enum QiankunjieTextStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case displayTitle
    case sectionTitle
    case listTitle
    case readerBody
    case uiBody
    case excerpt
    case metaCaption

    public var id: String { rawValue }

    public var baseSize: CGFloat {
        switch self {
        case .displayTitle: 24
        case .sectionTitle: 17
        case .listTitle: 14
        case .readerBody: 15
        case .uiBody: 13
        case .excerpt: 12.5
        case .metaCaption: 11.5
        }
    }

    public var weight: Font.Weight {
        switch self {
        case .displayTitle: .bold
        case .sectionTitle: .semibold
        case .listTitle: .semibold
        case .readerBody: .regular
        case .uiBody: .regular
        case .excerpt: .regular
        case .metaCaption: .medium
        }
    }

    public var lineHeightMultiplier: CGFloat {
        switch self {
        case .displayTitle: 1.32
        case .sectionTitle: 1.25
        case .listTitle: 1.38
        case .readerBody: 1.80
        case .uiBody: 1.45
        case .excerpt: 1.45
        case .metaCaption: 1.20
        }
    }

    /// 以 em 为单位的字距，配合 SwiftUI `.tracking` 使用。
    public var trackingEm: CGFloat {
        switch self {
        case .displayTitle: -0.025
        case .sectionTitle: -0.01
        case .listTitle: 0
        case .readerBody: 0
        case .uiBody: 0
        case .excerpt: 0
        case .metaCaption: 0.01
        }
    }

    public var lineLimit: Int? {
        switch self {
        case .displayTitle: 3
        case .listTitle: 2
        case .excerpt: 2
        case .metaCaption: 1
        default: nil
        }
    }
}

private struct QiankunjieAppFontScaleKey: EnvironmentKey {
    public static let defaultValue: CGFloat = 1
}

public extension EnvironmentValues {
    var qiankunjieAppFontScale: CGFloat {
        get { self[QiankunjieAppFontScaleKey.self] }
        set { self[QiankunjieAppFontScaleKey.self] = newValue }
    }
}

public extension View {
    func qiankunjieAppFontScale(_ scale: CGFloat) -> some View {
        environment(\.qiankunjieAppFontScale, scale)
    }

    func qiankunjieFont(_ role: QiankunjieFontRole) -> some View {
        modifier(QiankunjieFontModifier(role: role))
    }

    func qiankunjieFont(_ style: QiankunjieTextStyle) -> some View {
        modifier(QiankunjieTextStyleModifier(style: style))
    }
}

public struct QiankunjieFontModifier: ViewModifier {
    let role: QiankunjieFontRole
    @Environment(\.qiankunjieAppFontScale) private var scale

    public func body(content: Content) -> some View {
        content.font(QiankunjieTypography.font(role, scale: scale))
    }
}

public struct QiankunjieTextStyleModifier: ViewModifier {
    let style: QiankunjieTextStyle
    @Environment(\.qiankunjieAppFontScale) private var scale

    public func body(content: Content) -> some View {
        content.font(QiankunjieTypography.font(style, scale: scale))
    }
}

public enum QiankunjieTypography {
    public static func size(
        _ style: QiankunjieTextStyle,
        scale: CGFloat
    ) -> CGFloat {
        style.baseSize * clamped(scale)
    }

    public static func font(
        _ style: QiankunjieTextStyle,
        scale: CGFloat,
        weight: Font.Weight? = nil
    ) -> Font {
        .system(
            size: size(style, scale: scale),
            weight: weight ?? style.weight
        )
    }

    public static func font(
        _ role: QiankunjieFontRole,
        scale: CGFloat
    ) -> Font {
        switch role {
        case .headlineMedium:
            font(.displayTitle, scale: scale)
        case .headlineSmall:
            font(.sectionTitle, scale: scale)
        case .titleLarge:
            font(.sectionTitle, scale: scale)
        case .titleMedium:
            font(.listTitle, scale: scale)
        case .bodyLarge:
            font(.readerBody, scale: scale)
        case .bodyMedium:
            font(.uiBody, scale: scale)
        case .labelLarge:
            font(.uiBody, scale: scale, weight: .medium)
        case .labelMedium:
            font(.metaCaption, scale: scale)
        }
    }

    private static func clamped(_ scale: CGFloat) -> CGFloat {
        max(0.8, min(1.6, scale))
    }
}

/// 根级主题容器：解析当前主题色板并注入环境，同时统一 tint 与前景色。
public struct QiankunjieTheme<Content: View>: View {
    @Environment(\.colorScheme) private var environmentColorScheme
    private let style: AppThemeStyle
    private let explicitColorScheme: ColorScheme?
    private let content: Content

    public init(
        style: AppThemeStyle = .classicJade,
        colorScheme: ColorScheme? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.style = style
        self.explicitColorScheme = colorScheme
        self.content = content()
    }

    private var resolvedColorScheme: ColorScheme {
        explicitColorScheme ?? environmentColorScheme
    }

    private var palette: ResolvedThemePalette {
        ResolvedThemePalette.resolve(style: style, colorScheme: resolvedColorScheme)
    }

    public var body: some View {
        // 旧静态色板函数（600+ 调用点）通过活动主题桥接到同一套色板。
        // Phase 2/3 逐页迁移完成后可移除这个全局 shim。
        let _ = QiankunjieColors.activeThemeStyle = style

        content
            .fontDesign(.default)
            .environment(\.qiankunjiePalette, palette)
            .environment(\.qiankunjieThemeStyle, style)
            .tint(palette.accentGold)
            .foregroundStyle(palette.inkPrimary)
    }
}
