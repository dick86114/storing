import AppKit
import Testing
@testable import QiankunjieMac

@MainActor
@Suite("主窗口身份", .serialized)
struct MainWindowIdentityTests {
    @Test func 主窗口注册后禁止标签页并优先复用() {
        let window = NSWindow(
            contentRect: .zero,
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )

        MainWindowIdentity.configure(window)

        #expect(window.tabbingMode == .disallowed)
        #expect(MainWindowIdentity.existingWindow(in: []) === window)
    }

    @Test func 非翻转标题栏下按48pt顶栏中线计算目标纵向坐标() throws {
        let cases: [(superviewHeight: CGFloat, expectedOriginY: CGFloat)] = [
            (32, 1),
            (28, -3),
            (52, 21),
            (700, 669),
        ]

        for testCase in cases {
            let originY = try #require(
                TrafficLightAlignment.targetOriginY(
                    topBarHeight: 48,
                    superviewHeight: testCase.superviewHeight,
                    buttonHeight: 14,
                    isSuperviewFlipped: false
                )
            )
            #expect(originY == testCase.expectedOriginY)
            let centerFromTop = TrafficLightAlignment.centerYFromTop(
                originY: originY,
                buttonHeight: 14,
                superviewHeight: testCase.superviewHeight,
                isSuperviewFlipped: false
            )
            #expect(centerFromTop == 24)
        }
    }

    @Test func 翻转坐标系标题栏按48pt顶栏中线计算目标纵向坐标() throws {
        let originY = try #require(
            TrafficLightAlignment.targetOriginY(
                topBarHeight: 48,
                superviewHeight: 32,
                buttonHeight: 14,
                isSuperviewFlipped: true
            )
        )
        #expect(originY == 17)
        let centerFromTop = TrafficLightAlignment.centerYFromTop(
            originY: originY,
            buttonHeight: 14,
            superviewHeight: 32,
            isSuperviewFlipped: true
        )
        #expect(centerFromTop == 24)
    }

    @Test func 非法尺寸输入返回空值() {
        #expect(
            TrafficLightAlignment.targetOriginY(
                topBarHeight: 48,
                superviewHeight: 0,
                buttonHeight: 14,
                isSuperviewFlipped: false
            ) == nil
        )
        #expect(
            TrafficLightAlignment.targetOriginY(
                topBarHeight: 48,
                superviewHeight: -10,
                buttonHeight: 14,
                isSuperviewFlipped: false
            ) == nil
        )
        #expect(
            TrafficLightAlignment.targetOriginY(
                topBarHeight: 48,
                superviewHeight: 32,
                buttonHeight: 0,
                isSuperviewFlipped: false
            ) == nil
        )
        #expect(
            TrafficLightAlignment.targetOriginY(
                topBarHeight: 0,
                superviewHeight: 32,
                buttonHeight: 14,
                isSuperviewFlipped: false
            ) == nil
        )
    }

    @Test func 红绿灯配置后对齐24pt中线并在缩放换肤与退出全屏后保持稳定() throws {
        let window = NSWindow(
            contentRect: NSRect(x: -5000, y: -5000, width: 1000, height: 700),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        defer { window.orderOut(nil) }

        var originalXs: [NSWindow.ButtonType: CGFloat] = [:]
        for buttonType in TrafficLightAlignment.buttonTypes {
            if let button = window.standardWindowButton(buttonType) {
                originalXs[buttonType] = button.frame.origin.x
            }
        }

        MainWindowIdentity.configure(window)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        try assertTrafficLightsAligned(in: window, originalXs: originalXs)

        window.setFrame(NSRect(x: -5000, y: -5000, width: 1240, height: 820), display: true)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        try assertTrafficLightsAligned(in: window, originalXs: originalXs)

        window.setFrame(NSRect(x: -5000, y: -5000, width: 860, height: 640), display: true)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        try assertTrafficLightsAligned(in: window, originalXs: originalXs)

        window.appearance = NSAppearance(named: .darkAqua)
        window.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        try assertTrafficLightsAligned(in: window, originalXs: originalXs)

        window.appearance = NSAppearance(named: .aqua)
        window.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        try assertTrafficLightsAligned(in: window, originalXs: originalXs)

        if let closeButton = window.standardWindowButton(.closeButton) {
            closeButton.setFrameOrigin(NSPoint(x: closeButton.frame.origin.x, y: 9))
        }
        NotificationCenter.default.post(name: NSWindow.didExitFullScreenNotification, object: window)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        try assertTrafficLightsAligned(in: window, originalXs: originalXs)
    }

    private func assertTrafficLightsAligned(
        in window: NSWindow,
        originalXs: [NSWindow.ButtonType: CGFloat]
    ) throws {
        for buttonType in TrafficLightAlignment.buttonTypes {
            let button = try #require(window.standardWindowButton(buttonType))
            #expect(!button.isHidden)
            let inWindow = button.convert(button.bounds, to: nil)
            let centerFromTop = window.frame.height - inWindow.midY
            #expect(abs(centerFromTop - TrafficLightAlignment.targetCenterYFromTop) <= 0.5)
            if let expectedX = originalXs[buttonType] {
                #expect(abs(button.frame.origin.x - expectedX) <= 0.5)
            }
        }
    }
}
