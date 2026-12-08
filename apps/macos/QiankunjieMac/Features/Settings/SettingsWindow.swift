import AppKit
import QiankunjieDesignSystem
import SwiftUI

/// “应用与更新”标题行右侧的 GitHub 快捷入口。
struct GitHubStarButton: View {
    private static let repositoryURL = URL(string: "https://github.com/dick86114/storing")!
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        Button {
            NSWorkspace.shared.open(Self.repositoryURL)
        } label: {
            Label("GitHub", systemImage: "star.fill")
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.small)
        .tint(palette.accentGold)
        .accessibilityLabel("打开 GitHub 仓库并点 Star")
        .help("打开 GitHub 仓库")
    }
}
