import CoreGraphics

enum AppShellLayout: Equatable, Sendable {
    case threeColumns
    case listDetail(isReaderPrimary: Bool)
    case settings
}

/// 侧栏收起后「展开侧栏」按钮的落点。
///
/// 侧栏收起时始终只保留一个入口：列表栏存在就放在列表栏最左侧，
/// 只有列表栏本身也被隐藏（专注模式或两栏收起）时才交给阅读器/设置页，
/// 避免中栏与阅读器右栏同时出现两个展开按钮。
struct ShellRevealButtonPolicy: Sendable {
    struct Placement: OptionSet, Sendable {
        let rawValue: Int

        static let listColumn = Placement(rawValue: 1 << 0)
        static let detailColumn = Placement(rawValue: 1 << 1)
    }

    func placement(
        layout: AppShellLayout,
        isSidebarCollapsed: Bool,
        isFocusMode: Bool
    ) -> Placement {
        guard isSidebarCollapsed else { return [] }

        switch layout {
        case .threeColumns:
            // 三栏布局里列表栏仍在，除非专注模式把它一起隐藏。
            return isFocusMode ? .detailColumn : .listColumn
        case .listDetail, .settings:
            // 两栏布局的侧栏就是列表列，收起后列表已不可见；设置页没有列表栏。
            return .detailColumn
        }
    }
}

struct AppShellLayoutPolicy: Sendable {
    let threeColumnMinimumWidth: CGFloat

    init(threeColumnMinimumWidth: CGFloat = 900) {
        self.threeColumnMinimumWidth = threeColumnMinimumWidth
    }

    func layout(
        availableWidth: CGFloat,
        selectedArticleID: Int?,
        destination: AppDestination = .published
    ) -> AppShellLayout {
        if destination == .settings || destination == .admin || destination == .categories {
            return .settings
        }

        guard availableWidth >= threeColumnMinimumWidth else {
            return .listDetail(isReaderPrimary: selectedArticleID != nil)
        }
        return .threeColumns
    }
}
