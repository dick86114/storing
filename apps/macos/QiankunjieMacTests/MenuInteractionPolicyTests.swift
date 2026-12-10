import AppKit
import Testing
@testable import QiankunjieMac

@MainActor
@Suite("菜单交互与外观")
struct MenuInteractionPolicyTests {
    @Test func 悬停状态只在变化时更新() {
        #expect(MenuHoverPolicy.nextState(current: false, incoming: false) == nil)
        #expect(MenuHoverPolicy.nextState(current: true, incoming: true) == nil)
        #expect(MenuHoverPolicy.nextState(current: false, incoming: true) == true)
        #expect(MenuHoverPolicy.nextState(current: true, incoming: false) == false)
    }

    @Test func 菜单窗口与状态栏窗口交给系统管理外观() {
        #expect(
            AppearanceApplier.shouldManageAppearance(
                forWindowClassName: "NSMenuWindowManagerWindow"
            ) == false
        )
        #expect(
            AppearanceApplier.shouldManageAppearance(
                forWindowClassName: "NSStatusBarWindow"
            ) == false
        )
        #expect(
            AppearanceApplier.shouldManageAppearance(
                forWindowClassName: "NSWindow"
            ) == true
        )
    }

    @Test func 同语义外观不会被重复写入() {
        let aqua = NSAppearance(named: .aqua)
        let anotherAqua = NSAppearance(named: .aqua)
        let darkAqua = NSAppearance(named: .darkAqua)

        #expect(AppearanceApplier.appearancesMatch(nil, nil))
        #expect(AppearanceApplier.appearancesMatch(aqua, anotherAqua))
        #expect(!AppearanceApplier.appearancesMatch(aqua, darkAqua))
        #expect(!AppearanceApplier.appearancesMatch(nil, aqua))
        #expect(!AppearanceApplier.appearancesMatch(aqua, nil))
    }

    @Test func 浅色与深色菜单文字都有足够对比度() throws {
        let aqua = try #require(NSAppearance(named: .aqua))
        let darkAqua = try #require(NSAppearance(named: .darkAqua))

        #expect(MenuAppearanceContrast.systemMenuContrast(for: aqua) >= 4.5)
        #expect(MenuAppearanceContrast.systemMenuContrast(for: darkAqua) >= 4.5)
    }

    /// 回归：PR #14 把 effectiveAppearance 的 KVO 回调改成异步 Task，
    /// 写入外观后 KVO 再排队 apply，守卫失效，形成常驻刷新回路。
    /// 修复后重复应用同一外观不能再产生新的 effectiveAppearance 变更。
    @Test func 重复应用外观不会形成KVO回路() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 320),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.orderFront(nil)
        defer {
            AppearanceApplier.apply(.system)
            window.orderOut(nil)
            window.close()
        }

        AppearanceApplier.apply(.system)
        RunLoop.current.run(until: Date().addingTimeInterval(0.2))

        let counter = AppearanceChangeCounter()
        let observation = NSApp.observe(\.effectiveAppearance, options: [.new]) { _, _ in
            counter.increment()
        }
        defer { observation.invalidate() }

        AppearanceApplier.apply(.light)
        RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        let changesAfterFirstApply = counter.value

        AppearanceApplier.apply(.light)
        RunLoop.current.run(until: Date().addingTimeInterval(0.2))

        #expect(counter.value == changesAfterFirstApply)
        #expect(NSApp.appearance?.name == .aqua)

        // 「跟随系统」路径同样不能重复写 appearance：即使值都是 nil，
        // 重复调用 setter 也会再次触发 effectiveAppearance 的 KVO。
        AppearanceApplier.apply(.system)
        RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        let changesAfterSystemApply = counter.value

        AppearanceApplier.apply(.system)
        RunLoop.current.run(until: Date().addingTimeInterval(0.2))

        #expect(counter.value == changesAfterSystemApply)
        #expect(NSApp.appearance == nil)
    }
}

private final class AppearanceChangeCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    var value: Int {
        lock.lock()
        defer { lock.unlock() }
        return count
    }

    func increment() {
        lock.lock()
        count += 1
        lock.unlock()
    }
}
