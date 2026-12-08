import Testing
@testable import QiankunjieMac

struct AppShellLayoutPolicyTests {
    @Test func 宽度达到阈值时保持三栏() {
        let policy = AppShellLayoutPolicy(threeColumnMinimumWidth: 900)

        let layout = policy.layout(availableWidth: 900, selectedArticleID: nil)

        #expect(layout == .threeColumns)
    }

    @Test func 窄窗口未选择文章时列表优先() {
        let policy = AppShellLayoutPolicy(threeColumnMinimumWidth: 900)

        let layout = policy.layout(availableWidth: 899, selectedArticleID: nil)

        #expect(layout == .listDetail(isReaderPrimary: false))
    }

    @Test func 窄窗口选择文章后阅读区优先() {
        let policy = AppShellLayoutPolicy(threeColumnMinimumWidth: 900)

        let layout = policy.layout(availableWidth: 899, selectedArticleID: 42)

        #expect(layout == .listDetail(isReaderPrimary: true))
    }

    @Test func 设置类页面与历史任务都合并中栏和阅读栏() {
        let policy = AppShellLayoutPolicy(threeColumnMinimumWidth: 900)

        let wideLayout = policy.layout(availableWidth: 1000, selectedArticleID: nil, destination: .settings)
        let narrowLayout = policy.layout(availableWidth: 640, selectedArticleID: nil, destination: .settings)
        let adminLayout = policy.layout(availableWidth: 1000, selectedArticleID: nil, destination: .admin)
        let categoriesLayout = policy.layout(availableWidth: 1000, selectedArticleID: nil, destination: .categories)
        let historyLayout = policy.layout(availableWidth: 1000, selectedArticleID: nil, destination: .collectHistory)
        let narrowHistoryLayout = policy.layout(availableWidth: 640, selectedArticleID: nil, destination: .collectHistory)

        #expect(wideLayout == .settings)
        #expect(narrowLayout == .settings)
        #expect(adminLayout == .settings)
        #expect(categoriesLayout == .settings)
        // 历史任务页是「左列表 + 右正文」，跟随资料库的三栏/窄窗口策略。
        #expect(historyLayout == .threeColumns)
        #expect(narrowHistoryLayout == .listDetail(isReaderPrimary: false))
    }

    @Test func 侧栏收起时展开按钮只出现一次且优先落在列表栏() {
        let policy = ShellRevealButtonPolicy()

        // 三栏收起：列表栏仍在，只给列表栏。
        #expect(
            policy.placement(
                layout: .threeColumns,
                isSidebarCollapsed: true,
                isFocusMode: false
            ) == .listColumn
        )
        // 专注模式连列表栏一起隐藏，才交给阅读器。
        #expect(
            policy.placement(
                layout: .threeColumns,
                isSidebarCollapsed: true,
                isFocusMode: true
            ) == .detailColumn
        )
        // 两栏布局的侧栏就是列表列，收起后列表不可见。
        #expect(
            policy.placement(
                layout: .listDetail(isReaderPrimary: false),
                isSidebarCollapsed: true,
                isFocusMode: false
            ) == .detailColumn
        )
        // 设置页没有列表栏，由设置页自身提供入口。
        #expect(
            policy.placement(
                layout: .settings,
                isSidebarCollapsed: true,
                isFocusMode: false
            ) == .detailColumn
        )
    }

    @Test func 侧栏展开时不显示任何展开按钮() {
        let policy = ShellRevealButtonPolicy()
        let layouts: [AppShellLayout] = [
            .threeColumns,
            .listDetail(isReaderPrimary: false),
            .listDetail(isReaderPrimary: true),
            .settings,
        ]

        for layout in layouts {
            let placement = policy.placement(
                layout: layout,
                isSidebarCollapsed: false,
                isFocusMode: false
            )
            #expect(placement.isEmpty)
        }
    }

    @Test func 任意收起状态下展开按钮不会同时落在两栏() {
        let policy = ShellRevealButtonPolicy()
        let layouts: [AppShellLayout] = [
            .threeColumns,
            .listDetail(isReaderPrimary: false),
            .listDetail(isReaderPrimary: true),
            .settings,
        ]

        for layout in layouts {
            for isFocusMode in [false, true] {
                let placement = policy.placement(
                    layout: layout,
                    isSidebarCollapsed: true,
                    isFocusMode: isFocusMode
                )
                #expect(!placement.isEmpty)
                #expect(
                    !(placement.contains(.listColumn)
                        && placement.contains(.detailColumn))
                )
            }
        }
    }
}
