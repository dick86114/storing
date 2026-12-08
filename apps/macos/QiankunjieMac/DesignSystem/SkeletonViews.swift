import QiankunjieDesignSystem
import SwiftUI

/// 加载骨架的柔和流光。开启「减弱动态效果」时只保留静态骨架，不闪烁。
struct SkeletonShimmerModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.qiankunjiePalette) private var palette

    func body(content: Content) -> some View {
        content.overlay {
            if !reduceMotion {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                    GeometryReader { proxy in
                        let period: Double = 1.6
                        let progress = timeline.date.timeIntervalSinceReferenceDate
                            .truncatingRemainder(dividingBy: period) / period
                        LinearGradient(
                            colors: [
                                .clear,
                                palette.inkPrimary.opacity(0.10),
                                .clear,
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: max(72, proxy.size.width * 0.55))
                        .offset(x: -proxy.size.width * 0.7 + progress * proxy.size.width * 2.0)
                    }
                    .allowsHitTesting(false)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

extension View {
    func skeletonShimmer() -> some View {
        modifier(SkeletonShimmerModifier())
    }
}

struct SkeletonBlock: View {
    var width: CGFloat?
    var height: CGFloat = 12
    var cornerRadius: CGFloat = QiankunjieRadius.control
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(palette.subtleFill)
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(palette.hairline)
            }
            .frame(width: width, height: height)
    }
}

/// 文章列表加载态：与真实紧凑列表相同的封面、标题、摘要和元信息骨架。
struct ArticleListSkeletonView: View {
    var rowCount = 8
    @Environment(\.qiankunjiePalette) private var palette

    private let titleWidths: [CGFloat] = [0.82, 0.64, 0.74, 0.56, 0.78, 0.6, 0.69, 0.52]
    private let summaryWidths: [CGFloat] = [0.92, 0.72, 0.86, 0.65, 0.9, 0.76, 0.81, 0.62]

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 8) {
                ForEach(0..<rowCount, id: \.self) { index in
                    HStack(alignment: .top, spacing: 11) {
                        SkeletonBlock(width: 56, height: 56, cornerRadius: QiankunjieRadius.thumbnail)

                        VStack(alignment: .leading, spacing: 7) {
                            GeometryReader { proxy in
                                SkeletonBlock(
                                    width: proxy.size.width * titleWidths[index % titleWidths.count],
                                    height: 14
                                )
                            }
                            .frame(height: 14)

                            GeometryReader { proxy in
                                SkeletonBlock(
                                    width: proxy.size.width * summaryWidths[index % summaryWidths.count],
                                    height: 13
                                )
                            }
                            .frame(height: 13)

                            HStack(spacing: 8) {
                                SkeletonBlock(width: 74, height: 10)
                                SkeletonBlock(width: 52, height: 10)
                                Spacer(minLength: 0)
                            }
                        }

                        Spacer(minLength: 0)
                    }
                    .padding(.leading, 8)
                    .padding(.trailing, 12)
                    .padding(.vertical, 10)
                    .frame(minHeight: 94, alignment: .center)
                }
            }
            .padding(.leading, 12)
            .padding(.trailing, 8)
            .padding(.vertical, 10)
            .skeletonShimmer()
        }
        .scrollIndicators(.hidden)
        .background(palette.listBackground)
    }
}

/// 阅读器加载态：标题、元信息、正文段落与图片占位的骨架。
struct ReaderArticleSkeletonView: View {
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // 与「封面图置顶」后的真实版式一一对应：16:7 圆角封面骨架。
                RoundedRectangle(
                    cornerRadius: QiankunjieRadius.card,
                    style: .continuous
                )
                .fill(palette.subtleFill)
                .overlay {
                    RoundedRectangle(
                        cornerRadius: QiankunjieRadius.card,
                        style: .continuous
                    )
                    .strokeBorder(palette.hairline)
                }
                .aspectRatio(2.35, contentMode: .fit)
                .frame(maxWidth: .infinity)

                SkeletonBlock(width: 96, height: 11)

                VStack(alignment: .leading, spacing: 10) {
                    SkeletonBlock(width: nil, height: 30)
                        .frame(maxWidth: 520)
                    SkeletonBlock(width: nil, height: 30)
                        .frame(maxWidth: 380)
                }

                HStack(spacing: 10) {
                    SkeletonBlock(width: 82, height: 11)
                    SkeletonBlock(width: 96, height: 11)
                    SkeletonBlock(width: 56, height: 11)
                }

                SkeletonBlock(
                    width: nil,
                    height: 150,
                    cornerRadius: QiankunjieRadius.card
                )

                VStack(alignment: .leading, spacing: 12) {
                    ForEach(0..<9, id: \.self) { index in
                        SkeletonBlock(
                            width: nil,
                            height: 13,
                            cornerRadius: QiankunjieRadius.control
                        )
                        .frame(maxWidth: index % 4 == 3 ? 420 : .infinity)
                    }
                }

                SkeletonBlock(
                    width: nil,
                    height: 96,
                    cornerRadius: QiankunjieRadius.card
                )
                .frame(maxWidth: 520)

                VStack(alignment: .leading, spacing: 12) {
                    ForEach(0..<4, id: \.self) { _ in
                        SkeletonBlock(width: nil, height: 13)
                    }
                }
            }
            .padding(.horizontal, 40)
            .padding(.top, 34)
            .padding(.bottom, 60)
            .frame(maxWidth: 820, alignment: .leading)
            .frame(maxWidth: .infinity)
            .skeletonShimmer()
        }
        .scrollIndicators(.hidden)
        .background(palette.canvasBackground)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("正在加载文章")
    }
}
