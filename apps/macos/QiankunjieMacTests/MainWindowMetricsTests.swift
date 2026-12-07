import CoreGraphics
import Testing
@testable import QiankunjieMac

@Suite("主窗口尺寸")
struct MainWindowMetricsTests {
    @Test func 首次打开使用优雅的桌面默认尺寸() {
        #expect(MainWindowMetrics.defaultSize == CGSize(width: 1380, height: 880))
        #expect(
            MainWindowMetrics.legacyOversizedDefaultSize
                == CGSize(width: 3300, height: 2148)
        )
    }

    @Test func 默认尺寸会收敛到屏幕可用区域的百分之八十五() {
        let smallScreen = CGSize(width: 1200, height: 900)
        #expect(
            MainWindowMetrics.resolvedSize(forVisibleFrame: smallScreen)
                == CGSize(width: 1020, height: 765)
        )

        let largeScreen = CGSize(width: 5000, height: 3000)
        #expect(
            MainWindowMetrics.resolvedSize(forVisibleFrame: largeScreen)
                == MainWindowMetrics.defaultSize
        )

        // 实测主屏可用区域，确认不会溢出屏幕且保留桌面留白。
        let measuredScreen = CGSize(width: 2512, height: 1410)
        #expect(
            MainWindowMetrics.resolvedSize(forVisibleFrame: measuredScreen)
                == MainWindowMetrics.defaultSize
        )
    }

    @Test func 只对首次打开和仍是旧默认尺寸的窗口套用新尺寸() {
        let legacy = MainWindowMetrics.previousDefaultSize
        let legacyOversized = MainWindowMetrics.legacyOversizedDefaultSize
        let custom = CGSize(width: 900, height: 700)

        #expect(MainWindowMetrics.shouldApplyDefaultSize(isApplied: false, currentFrameSize: legacy))
        #expect(MainWindowMetrics.shouldApplyDefaultSize(isApplied: false, currentFrameSize: custom))
        #expect(MainWindowMetrics.shouldApplyDefaultSize(isApplied: true, currentFrameSize: legacy))
        #expect(MainWindowMetrics.shouldApplyDefaultSize(isApplied: true, currentFrameSize: legacyOversized))
        #expect(!MainWindowMetrics.shouldApplyDefaultSize(isApplied: true, currentFrameSize: custom))
    }
}
