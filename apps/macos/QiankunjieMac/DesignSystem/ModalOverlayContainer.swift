import QiankunjieDesignSystem
import SwiftUI

/// 统一的模态浮窗底座：通透毛玻璃蒙层、居中内容、Esc 与点击空白关闭。
///
/// 搜索与快速采集共用这一层，保证「去整窗焦点黄边、轻暗幕、无多余外框」
/// 的视觉标准一致；`.focusEffectDisabled()` 必须与 `.focusable()` 成对出现，
/// 否则 macOS 会沿整窗绘制系统焦点描边。
struct ModalOverlayContainer<Content: View>: View {
    let onDismiss: () -> Void
    @ViewBuilder let content: () -> Content
    @Environment(\.colorScheme) private var colorScheme

    init(
        onDismiss: @escaping () -> Void,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.onDismiss = onDismiss
        self.content = content
    }

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture(perform: onDismiss)

            // 轻暗幕只压住后方景深，让三栏界面柔和透出而不是发黑。
            Rectangle()
                .fill(Color.black.opacity(colorScheme == .dark ? 0.18 : 0.08))
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture(perform: onDismiss)

            content()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .focusEffectDisabled()
        .onExitCommand(perform: onDismiss)
    }
}

/// 统一的浮窗关闭按钮：24pt 圆形、悬停轻主题底、支持 Esc 提示。
struct ModalCloseButton: View {
    var helpText = "关闭（Esc）"
    let action: () -> Void
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(palette.inkMuted)
                .frame(width: 24, height: 24)
                .background {
                    Circle()
                        .fill(palette.subtleFill)
                }
                .overlay {
                    Circle()
                        .strokeBorder(palette.hairline)
                }
                .contentShape(Circle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .help(helpText)
        .accessibilityLabel("关闭")
    }
}
