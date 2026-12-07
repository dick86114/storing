import AppKit
import SwiftUI
import Testing
@testable import QiankunjieDesignSystem

@Suite("双主题色板")
struct ThemePaletteTests {
    @Test func 四套色板的语义令牌完整且满足对比度基线() {
        for style in AppThemeStyle.allCases {
            for colorScheme in [ColorScheme.light, .dark] {
                let palette = ResolvedThemePalette.resolve(
                    style: style,
                    colorScheme: colorScheme
                )
                核验(
                    palette,
                    context: "\(style.displayName) · \(colorScheme == .dark ? "深色" : "浅色")"
                )
            }
        }
    }

    private func 核验(
        _ palette: ResolvedThemePalette,
        context: String
    ) {
        let colors = Mirror(reflecting: palette).children.compactMap {
            $0.value as? Color
        }

        #expect(colors.count >= 20, "\(context)：语义 Token 数量不足")

        for color in colors {
            #expect(alpha(of: color) > 0.001, "\(context)：存在全透明 Token")
        }

        // 正文与辅助文字按 WCAG AA 普通文本 4.5:1 基线，同时覆盖主纸面与列表底色。
        for token in [palette.inkPrimary, palette.inkSecondary, palette.inkMuted] {
            #expect(
                contrastRatio(token, on: palette.canvasBackground) >= 4.5,
                "\(context)：文字 Token 在主纸面上低于 4.5:1"
            )
            #expect(
                contrastRatio(token, on: palette.listBackground) >= 4.5,
                "\(context)：文字 Token 在列表底色上低于 4.5:1"
            )
        }

        // 强调色作为图标、描边与标签等 UI 组件，按 WCAG 1.4.11 的 3:1 基线。
        for token in [palette.accentGold, palette.accentJade, palette.semanticError] {
            #expect(
                contrastRatio(token, on: palette.canvasBackground) >= 3.0,
                "\(context)：强调色在纸面上低于 3:1"
            )
        }

        // 金底反色字：主金作为大号/粗体按钮底色按 3:1；深阶金承担普通字号时按 4.5:1。
        #expect(
            contrastRatio(palette.onAccentGold, on: palette.accentGold) >= 3.0,
            "\(context)：金底反色字低于 3:1"
        )
        #expect(
            contrastRatio(palette.onAccentGold, on: palette.accentGoldDeep) >= 4.5,
            "\(context)：深阶金底反色字低于 4.5:1"
        )
    }

    private func alpha(of color: Color) -> CGFloat {
        rgba(color).alpha
    }

    private func contrastRatio(_ foreground: Color, on background: Color) -> CGFloat {
        let foregroundRGBA = rgba(foreground)
        let backgroundRGBA = rgba(background)
        let alpha = foregroundRGBA.alpha

        let composited = (
            red: foregroundRGBA.red * alpha + backgroundRGBA.red * (1 - alpha),
            green: foregroundRGBA.green * alpha + backgroundRGBA.green * (1 - alpha),
            blue: foregroundRGBA.blue * alpha + backgroundRGBA.blue * (1 - alpha)
        )

        let foregroundLuminance = luminance(composited)
        let backgroundLuminance = luminance(
            (red: backgroundRGBA.red, green: backgroundRGBA.green, blue: backgroundRGBA.blue)
        )
        let lighter = max(foregroundLuminance, backgroundLuminance)
        let darker = min(foregroundLuminance, backgroundLuminance)
        return (lighter + 0.05) / (darker + 0.05)
    }

    private func rgba(_ color: Color) -> (
        red: CGFloat,
        green: CGFloat,
        blue: CGFloat,
        alpha: CGFloat
    ) {
        guard let resolved = NSColor(color).usingColorSpace(.sRGB) else {
            return (0, 0, 0, 0)
        }
        return (
            resolved.redComponent,
            resolved.greenComponent,
            resolved.blueComponent,
            resolved.alphaComponent
        )
    }

    private func luminance(
        _ components: (red: CGFloat, green: CGFloat, blue: CGFloat)
    ) -> CGFloat {
        func linear(_ value: CGFloat) -> CGFloat {
            value <= 0.04045
                ? value / 12.92
                : pow((value + 0.055) / 1.055, 2.4)
        }

        return 0.2126 * linear(components.red)
            + 0.7152 * linear(components.green)
            + 0.0722 * linear(components.blue)
    }
}

@Suite("排版标尺")
struct TypographyScaleTests {
    @Test func 语义角色基准字号符合定稿标尺() {
        #expect(QiankunjieTextStyle.displayTitle.baseSize == 24)
        #expect(QiankunjieTextStyle.sectionTitle.baseSize == 17)
        #expect(QiankunjieTextStyle.listTitle.baseSize == 14)
        #expect(QiankunjieTextStyle.readerBody.baseSize == 15)
        #expect(QiankunjieTextStyle.uiBody.baseSize == 13)
        #expect(QiankunjieTextStyle.excerpt.baseSize == 12.5)
        #expect(QiankunjieTextStyle.metaCaption.baseSize == 11.5)
    }

    @Test(arguments: UIScalePreset.allCases)
    func 每一档缩放下字号链保持严格单调(_ preset: UIScalePreset) {
        let sizes = Dictionary(
            uniqueKeysWithValues: QiankunjieTextStyle.allCases.map {
                ($0, QiankunjieTypography.size($0, scale: preset.scale))
            }
        )

        let displayTitle = sizes[.displayTitle] ?? 0
        let sectionTitle = sizes[.sectionTitle] ?? 0
        let listTitle = sizes[.listTitle] ?? 0
        let uiBody = sizes[.uiBody] ?? 0
        let metaCaption = sizes[.metaCaption] ?? 0

        #expect(
            displayTitle > sectionTitle,
            "\(preset.displayName)：displayTitle 必须大于 sectionTitle"
        )
        #expect(
            sectionTitle > listTitle,
            "\(preset.displayName)：sectionTitle 必须大于 listTitle"
        )
        #expect(
            listTitle > uiBody,
            "\(preset.displayName)：listTitle 必须大于 uiBody"
        )
        #expect(
            uiBody >= metaCaption,
            "\(preset.displayName)：uiBody 不能小于 metaCaption"
        )
    }

    @Test func 三档缩放标尺数值符合定稿() {
        #expect(UIScalePreset.compact.scale == 0.92)
        #expect(UIScalePreset.standard.scale == 1.00)
        #expect(UIScalePreset.large.scale == 1.10)
    }
}

@Suite("圆角与材质")
struct RadiusAndGlassTests {
    @Test func 圆角令牌收敛为三档() {
        #expect(QiankunjieRadius.control == 7)
        #expect(QiankunjieRadius.card == 11)
        #expect(QiankunjieRadius.sheet == 15)
    }

    @Test func 玻璃角色保持Android语义顺序() {
        #expect(LiquidGlassRole.allCases == [.panel, .chrome, .control, .accent])
    }

    @Test func 深色玻璃不再退化为不透明纯色盒() {
        for role in LiquidGlassRole.allCases {
            let tokens = role.tokens(for: .dark)
            #expect(tokens.surfaceOpacity < 1)
            #expect(tokens.highlightOpacity > 0)
            #expect(tokens.shadowRadius > 0)
        }
    }
}

@MainActor
@Suite("旧色板桥接", .serialized)
struct LegacyColorBridgeTests {
    @Test func 旧静态色板函数跟随活动主题() {
        let original = QiankunjieColors.activeThemeStyle
        defer { QiankunjieColors.activeThemeStyle = original }

        QiankunjieColors.activeThemeStyle = .classicJade
        断言同色(
            QiankunjieColors.accent(for: .light),
            ResolvedThemePalette.resolve(style: .classicJade, colorScheme: .light).accentGold
        )
        断言同色(
            QiankunjieColors.background(for: .dark),
            ResolvedThemePalette.resolve(style: .classicJade, colorScheme: .dark).canvasBackground
        )

        QiankunjieColors.activeThemeStyle = .obsidianGold
        断言同色(
            QiankunjieColors.accent(for: .dark),
            ResolvedThemePalette.resolve(style: .obsidianGold, colorScheme: .dark).accentGold
        )
        断言同色(
            QiankunjieColors.surface(for: .light),
            ResolvedThemePalette.resolve(style: .obsidianGold, colorScheme: .light).elevatedSurface
        )
    }

    private func 断言同色(_ lhs: Color, _ rhs: Color) {
        let left = rgba(lhs)
        let right = rgba(rhs)

        #expect(abs(left.red - right.red) < 0.002)
        #expect(abs(left.green - right.green) < 0.002)
        #expect(abs(left.blue - right.blue) < 0.002)
        #expect(abs(left.alpha - right.alpha) < 0.002)
    }

    private func rgba(_ color: Color) -> (
        red: CGFloat,
        green: CGFloat,
        blue: CGFloat,
        alpha: CGFloat
    ) {
        guard let resolved = NSColor(color).usingColorSpace(.sRGB) else {
            return (0, 0, 0, 0)
        }
        return (
            resolved.redComponent,
            resolved.greenComponent,
            resolved.blueComponent,
            resolved.alphaComponent
        )
    }
}

@Test func 文章封面回退色保持Android四组配色并稳定循环() {
    #expect(ArticleCoverFallback.forArticle(0) == ArticleCoverFallback(startHex: 0xB64A3C, endHex: 0xF3B16D))
    #expect(ArticleCoverFallback.forArticle(1) == ArticleCoverFallback(startHex: 0x3E6674, endHex: 0x8EC0B8))
    #expect(ArticleCoverFallback.forArticle(2) == ArticleCoverFallback(startHex: 0x6A536E, endHex: 0xC6A6C8))
    #expect(ArticleCoverFallback.forArticle(-1) == ArticleCoverFallback(startHex: 0x78623A, endHex: 0xE2C783))
}

@Test func 品牌资源名称与Android迁移文件一一对应() {
    #expect(BrandAssetName.allCases.map(\.rawValue) == [
        "BrandLogo",
        "QiankunjieMark",
        "WechatSource",
        "EmptyLibraryLight",
        "EmptyLibraryDark",
    ])
}
