import QiankunjieDesignSystem
import SwiftUI

/// 应用内统一的轻量按钮交互。
///
/// 悬停只使用极轻的主题填充色，不做缩放、提亮或全局光标覆写；
/// macOS 原生控件继续保持系统标准光标。
struct QiankunjiePlainButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        QiankunjiePlainButtonBody(configuration: configuration)
    }
}

private struct QiankunjiePlainButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.qiankunjiePalette) private var palette
    @State private var isHovering = false

    var body: some View {
        configuration.label
            .background {
                RoundedRectangle(
                    cornerRadius: QiankunjieRadius.control,
                    style: .continuous
                )
                .fill(isHovering && isEnabled ? palette.subtleFill : .clear)
            }
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(.easeOut(duration: 0.16), value: isHovering)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .onHover { hovering in
                isHovering = hovering
            }
            .onDisappear {
                isHovering = false
            }
    }
}

private struct QiankunjieInteractiveHoverModifier: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.qiankunjiePalette) private var palette
    let isActive: Bool
    @State private var isHovering = false

    func body(content: Content) -> some View {
        content
            .overlay {
                RoundedRectangle(
                    cornerRadius: QiankunjieRadius.control,
                    style: .continuous
                )
                .fill(
                    isHovering && isEnabled && isActive
                        ? palette.subtleFill
                        : .clear
                )
                .allowsHitTesting(false)
            }
            .animation(.easeOut(duration: 0.16), value: isHovering)
            .onHover { hovering in
                isHovering = hovering
            }
            .onDisappear {
                isHovering = false
            }
    }
}

extension View {
    /// 给自定义 `onTapGesture` 区域补充与普通按钮一致的轻柔悬停底色。
    func qiankunjieInteractiveHover(isActive: Bool = true) -> some View {
        modifier(QiankunjieInteractiveHoverModifier(isActive: isActive))
    }
}
