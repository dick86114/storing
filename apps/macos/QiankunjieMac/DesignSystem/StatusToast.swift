import QiankunjieDesignSystem
import SwiftUI

/// 操作成功后的弱提醒：浮层自动消失，不需要用户点击确认。
struct StatusToastView: View {
    let text: String
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(palette.accentGold)

            Text(text)
                .qiankunjieFont(.labelMedium)
                .foregroundStyle(palette.inkPrimary)
                .lineLimit(2)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(palette.elevatedSurface, in: Capsule())
        .overlay {
            Capsule()
                .strokeBorder(palette.hairlineStrong)
        }
        .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
        .accessibilityElement(children: .combine)
        .allowsHitTesting(false)
    }
}

private struct StatusToastModifier: ViewModifier {
    @Binding var message: String?
    var duration: Duration = .milliseconds(2400)

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if let message {
                    StatusToastView(text: message)
                        .padding(.top, 10)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .task(id: message) {
                            try? await Task.sleep(for: duration)
                            guard !Task.isCancelled else { return }
                            withAnimation(.easeOut(duration: 0.2)) {
                                self.message = nil
                            }
                        }
                        .allowsHitTesting(false)
                }
            }
            .animation(.easeOut(duration: 0.2), value: message)
    }
}

extension View {
    /// 操作结果的弱提醒：浮在顶部、自动消失，不需要点击确认。
    func statusToast(message: Binding<String?>) -> some View {
        modifier(StatusToastModifier(message: message))
    }
}
