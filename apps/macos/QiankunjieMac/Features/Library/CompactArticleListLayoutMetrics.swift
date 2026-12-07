import CoreGraphics
import QiankunjieDesignSystem

enum ArticleListPresentationMode: String, CaseIterable, Identifiable, Sendable {
    case compactList
    case card

    var id: String { rawValue }

    var title: String {
        switch self {
        case .compactList: "列表"
        case .card: "卡片"
        }
    }

    var systemImage: String {
        switch self {
        case .compactList: "list.bullet.rectangle"
        case .card: "rectangle.grid.1x2"
        }
    }
}

struct CompactArticleListLayoutMetrics: Equatable, Sendable {
    /// 无摘要行 82pt；两行摘要自然增高到约 106pt，落在 102–112pt 验收区间。
    let rowHeight: CGFloat
    let rowCoverSize: CGFloat
    let rowCoverCornerRadius: CGFloat
    let rowCoverAspectRatio: CGFloat
    let cardCoverAspectRatio: CGFloat

    init() {
        self.rowHeight = 82
        // 左右布局用 56pt 小封面，卡片视图保留微信公众号头条封面比例。
        self.rowCoverSize = 56
        self.rowCoverCornerRadius = QiankunjieRadius.thumbnail
        self.rowCoverAspectRatio = 1
        self.cardCoverAspectRatio = 2.35
    }

    /// 有 AI 摘要的行落在 102–112pt 的双行摘要区间；无摘要行维持 82pt。
    func rowMinHeight(hasSummary: Bool) -> CGFloat {
        hasSummary ? 102 : rowHeight
    }

    /// 列表与卡片最多展示 2 个精选标签，避免胶囊与描边堆砌。
    func visibleTags(_ tags: [String]) -> [CompactArticleTagDisplay] {
        tags.prefix(2).map { tag in
            CompactArticleTagDisplay(
                id: tag,
                text: tag
            )
        }
    }
}

struct CompactArticleTagDisplay: Identifiable, Equatable, Sendable {
    let id: String
    let text: String
}
