import SwiftUI

public enum LiquidGlassRole: CaseIterable, Sendable {
    case panel
    case chrome
    case control
    case accent
}

public struct LiquidGlassTokens: Equatable, Sendable {
    public let surfaceOpacity: Double
    public let borderOpacity: Double
    public let highlightOpacity: Double
    public let shadowOpacity: Double
    public let shadowRadius: CGFloat

    public init(
        surfaceOpacity: Double,
        borderOpacity: Double,
        highlightOpacity: Double,
        shadowOpacity: Double,
        shadowRadius: CGFloat
    ) {
        self.surfaceOpacity = surfaceOpacity
        self.borderOpacity = borderOpacity
        self.highlightOpacity = highlightOpacity
        self.shadowOpacity = shadowOpacity
        self.shadowRadius = shadowRadius
    }
}

public extension LiquidGlassRole {
    func tokens(for colorScheme: ColorScheme) -> LiquidGlassTokens {
        switch colorScheme {
        case .light:
            return lightTokens
        case .dark:
            return darkTokens
        @unknown default:
            return lightTokens
        }
    }

    private var lightTokens: LiquidGlassTokens {
        switch self {
        case .panel:
            LiquidGlassTokens(
                surfaceOpacity: 0.52,
                borderOpacity: 0.90,
                highlightOpacity: 0.85,
                shadowOpacity: 0.12,
                shadowRadius: 14
            )
        case .chrome:
            LiquidGlassTokens(
                surfaceOpacity: 0.60,
                borderOpacity: 0.90,
                highlightOpacity: 0.90,
                shadowOpacity: 0.16,
                shadowRadius: 18
            )
        case .control:
            LiquidGlassTokens(
                surfaceOpacity: 0.40,
                borderOpacity: 0.85,
                highlightOpacity: 0.75,
                shadowOpacity: 0.10,
                shadowRadius: 6
            )
        case .accent:
            LiquidGlassTokens(
                surfaceOpacity: 0.50,
                borderOpacity: 0.90,
                highlightOpacity: 0.90,
                shadowOpacity: 0.16,
                shadowRadius: 12
            )
        }
    }

    private var darkTokens: LiquidGlassTokens {
        switch self {
        case .panel:
            LiquidGlassTokens(
                surfaceOpacity: 0.72,
                borderOpacity: 0.90,
                highlightOpacity: 0.35,
                shadowOpacity: 0.30,
                shadowRadius: 18
            )
        case .chrome:
            LiquidGlassTokens(
                surfaceOpacity: 0.78,
                borderOpacity: 0.95,
                highlightOpacity: 0.40,
                shadowOpacity: 0.34,
                shadowRadius: 22
            )
        case .control:
            LiquidGlassTokens(
                surfaceOpacity: 0.60,
                borderOpacity: 0.85,
                highlightOpacity: 0.25,
                shadowOpacity: 0.18,
                shadowRadius: 8
            )
        case .accent:
            LiquidGlassTokens(
                surfaceOpacity: 0.70,
                borderOpacity: 0.90,
                highlightOpacity: 0.35,
                shadowOpacity: 0.32,
                shadowRadius: 14
            )
        }
    }
}

/// 统一的半透毛玻璃表面。
///
/// 浅色下降低白色盖层，让材质保持通透；深色下不再退化为 `opacity: 1`
/// 的纯色方盒，而是半透暗色底 + 柔和投影 + 顶缘 1pt 渐隐高光。
public struct GlassSurface<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.qiankunjiePalette) private var palette

    private let role: LiquidGlassRole
    private let cornerRadius: CGFloat
    private let tint: Color?
    private let showsBorder: Bool
    private let content: Content

    public init(
        role: LiquidGlassRole = .panel,
        cornerRadius: CGFloat = QiankunjieRadius.card,
        tint: Color? = nil,
        showsBorder: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        self.role = role
        self.cornerRadius = cornerRadius
        self.tint = tint
        self.showsBorder = showsBorder
        self.content = content()
    }

    public var body: some View {
        let tokens = role.tokens(for: colorScheme)
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let surface = tint ?? surfaceColor
        let border = palette.hairlineStrong.opacity(tokens.borderOpacity)
        let highlight = highlightColor.opacity(tokens.highlightOpacity)

        content
            .background {
                ZStack {
                    shape.fill(materialStyle)
                    shape.fill(surface.opacity(tokens.surfaceOpacity))
                }
            }
            .overlay(alignment: .top) {
                LinearGradient(
                    colors: [.clear, highlight, .clear],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(height: 1)
                .padding(.horizontal, max(2, cornerRadius * 0.6))
                .allowsHitTesting(false)
            }
            .overlay {
                if showsBorder {
                    shape.strokeBorder(border, lineWidth: 0.8)
                }
            }
            .clipShape(shape)
            .shadow(
                color: shadowColor.opacity(tokens.shadowOpacity),
                radius: tokens.shadowRadius,
                y: tokens.shadowRadius > 0 ? 3 : 0
            )
    }

    private var materialStyle: AnyShapeStyle {
        switch role {
        case .panel, .chrome, .accent:
            AnyShapeStyle(.regularMaterial)
        case .control:
            AnyShapeStyle(.thinMaterial)
        }
    }

    private var surfaceColor: Color {
        switch role {
        case .panel, .chrome:
            palette.popoverSurface
        case .control, .accent:
            palette.elevatedSurface
        }
    }

    private var highlightColor: Color {
        colorScheme == .dark ? palette.goldShimmer : .white
    }

    private var shadowColor: Color {
        colorScheme == .dark ? .black : palette.inkPrimary
    }
}
