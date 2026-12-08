import QiankunjieCore
import QiankunjieDesignSystem
import SwiftUI

struct ReadingProgressTrack: View {
    let progress: Double
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(palette.hairline)
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [palette.accentGold, palette.accentJade],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(0, proxy.size.width * min(1, max(0, progress))))
            }
        }
        .frame(height: 2)
        .animation(.easeOut(duration: 0.16), value: progress)
        .accessibilityElement()
        .accessibilityLabel("阅读进度")
        .accessibilityValue("\(Int(progress * 100))%")
    }
}

struct ReaderWelcomeView: View {
    let pendingCount: Int
    let lastRead: ReadingActivityStore.LastRead?
    let onOpenLastRead: (Int) -> Void
    let onCollect: () -> Void
    let onSearch: () -> Void
    let onCollectHistory: () -> Void
    let onOpenSettings: () -> Void

    @Environment(\.qiankunjiePalette) private var palette
    @State private var failedResumeCoverURL: URL?

    var body: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 12)

            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                palette.accentGold.opacity(0.16),
                                palette.accentGold.opacity(0.02),
                                .clear,
                            ],
                            center: .center,
                            startRadius: 2,
                            endRadius: 60
                        )
                    )
                    .frame(width: 120, height: 120)
                BrandAssetName.brandLogo.image
                    .resizable()
                    .scaledToFit()
                    .frame(width: 64, height: 64)
                    .shadow(color: palette.accentGold.opacity(0.18), radius: 18)
                    .accessibilityLabel(BrandAssetName.brandLogo.accessibilityLabel)
            }

            VStack(spacing: 7) {
                Text(pendingCount > 0 ? "秘境案头 · 今日待阅 \(pendingCount) 篇" : "秘境案头 · 今日已清")
                    .font(.system(size: 24, weight: .bold))
                    .tracking(-0.4)
                    .foregroundStyle(palette.inkPrimary)
                    .multilineTextAlignment(.center)

                Text("从左侧收件箱挑一篇，或让戒灵替你提纯长文。")
                    .font(.system(size: 13))
                    .foregroundStyle(palette.inkMuted)
            }

            if let lastRead {
                resumeCard(lastRead)
                    .padding(.top, 2)
            }

            shortcutGrid
                .padding(.top, 4)

            Spacer(minLength: 12)
        }
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 32)
    }

    private func resumeCard(_ lastRead: ReadingActivityStore.LastRead) -> some View {
        Button {
            onOpenLastRead(lastRead.articleID)
        } label: {
            HStack(spacing: 14) {
                if let coverURL = CompactArticleListView.validCoverURL(from: lastRead.coverURL),
                   failedResumeCoverURL != coverURL {
                    resumeCover(url: coverURL)
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "bookmark.fill")
                            .font(.system(size: 9, weight: .semibold))
                        Text("继续上次阅读")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(palette.accentGold)

                    Text(lastRead.title.decodingHTMLEntities)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(palette.inkPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: 8) {
                        GeometryReader { proxy in
                            ZStack(alignment: .leading) {
                                Capsule().fill(palette.hairlineStrong)
                                Capsule()
                                    .fill(
                                        LinearGradient(
                                            colors: [palette.accentGold, palette.accentJade],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .frame(width: proxy.size.width * min(1, max(0.02, lastRead.progress)))
                            }
                        }
                        .frame(height: 3)

                        Text("\(Int(lastRead.progress * 100))%")
                            .font(.system(size: 10.5, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(palette.inkMuted)
                    }
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.inkMuted)
            }
            .padding(14)
            .background(palette.aiGlowWash)
            .background(palette.accentSoftPill.opacity(0.5))
            .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous)
                    .strokeBorder(palette.accentBorder, lineWidth: 1)
            }
            .overlay(alignment: .top) {
                LinearGradient(
                    colors: [.clear, palette.goldShimmer, .clear],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(height: 1)
                .padding(.horizontal, 16)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .accessibilityLabel("继续阅读 \(lastRead.title.decodingHTMLEntities)")
    }

    private func resumeCover(url: URL) -> some View {
        AsyncImage(url: url) { phase in
            switch phase {
            case .success(let image):
                image
                    .resizable()
                    .scaledToFill()
            case .empty:
                palette.subtleFill
            case .failure:
                Color.clear
                    .onAppear {
                        failedResumeCoverURL = url
                    }
            @unknown default:
                Color.clear
            }
        }
        .frame(width: 48, height: 48)
        .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.thumbnail, style: .continuous))
    }

    private var shortcutGrid: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 10),
                GridItem(.flexible(), spacing: 10),
            ],
            spacing: 10
        ) {
            shortcutCard(
                title: "快速采集",
                shortcut: "⌥⌘S",
                systemImage: "plus.circle",
                action: onCollect
            )
            shortcutCard(
                title: "搜索资料库",
                shortcut: "⌘K",
                systemImage: "magnifyingglass",
                action: onSearch
            )
            shortcutCard(
                title: "采集历史",
                shortcut: nil,
                systemImage: "clock.arrow.circlepath",
                action: onCollectHistory
            )
            shortcutCard(
                title: "设置",
                shortcut: "⌘,",
                systemImage: "gearshape",
                action: onOpenSettings
            )
        }
    }

    private func shortcutCard(
        title: String,
        shortcut: String?,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(palette.accentGold)
                    .frame(width: 20)

                Text(title)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(palette.inkSecondary)
                    .lineLimit(1)

                Spacer(minLength: 0)

                if let shortcut {
                    Text(shortcut)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(palette.inkMuted)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 48)
            .background(palette.subtleFill)
            .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous)
                    .strokeBorder(palette.hairline)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .accessibilityLabel(title)
    }
}
