import Foundation
import Testing
@testable import QiankunjieMac

@MainActor
struct ReadingActivityStoreTests {
    @Test func 打开文章后从未读变为已读并计入今日阅历() {
        let clock = TestClock(iso: "2026-12-07T09:00:00Z")
        let store = makeStore(clock: clock)

        #expect(!store.isRead(1001))
        #expect(store.todayReadCount == 0)
        #expect(store.streakDays == 0)

        store.markRead(articleID: 1001)

        #expect(store.isRead(1001))
        #expect(store.todayReadCount == 1)
        #expect(store.streakDays == 1)
    }

    @Test func 同一天重复打开同一篇不重复计数() {
        let clock = TestClock(iso: "2026-12-07T09:00:00Z")
        let store = makeStore(clock: clock)

        store.markRead(articleID: 1001)
        store.markRead(articleID: 1001)

        #expect(store.todayReadCount == 1)
    }

    @Test func 连续两天阅读累计连续天数并在断档后归零() {
        let clock = TestClock(iso: "2026-12-07T09:00:00Z")
        let store = makeStore(clock: clock)

        store.markRead(articleID: 1001)
        clock.advance(days: 1)
        store.markRead(articleID: 1002)

        #expect(store.todayReadCount == 1)
        #expect(store.streakDays == 2)

        clock.advance(days: 2)
        #expect(store.todayReadCount == 0)
        #expect(store.streakDays == 0)
    }

    @Test func 今天还没读时连续天数从昨天继续计算() {
        let clock = TestClock(iso: "2026-12-07T09:00:00Z")
        let store = makeStore(clock: clock)

        store.markRead(articleID: 1001)
        clock.advance(days: 1)

        #expect(store.todayReadCount == 0)
        #expect(store.streakDays == 1)
    }

    @Test func 续读记录按用户隔离并持久化进度() {
        let clock = TestClock(iso: "2026-12-07T09:00:00Z")
        let defaults = makeDefaults()
        let first = ReadingActivityStore(defaults: defaults, now: { clock.now })
        first.prepareUser(7)
        first.markRead(articleID: 1001)
        first.recordLastRead(
            articleID: 1001,
            title: "长文",
            coverURL: "https://example.com/cover.jpg",
            progress: 0.42
        )
        // 进度写入为 1.5s 防抖，验证前显式落盘（失焦/关闭阅读器时也会调用）。
        first.flushLastRead()

        let restored = ReadingActivityStore(defaults: defaults, now: { clock.now })
        restored.prepareUser(7)

        #expect(restored.isRead(1001))
        #expect(restored.todayReadCount == 1)
        #expect(restored.lastRead?.articleID == 1001)
        #expect(restored.lastRead?.progress == 0.42)

        restored.prepareUser(8)
        #expect(!restored.isRead(1001))
        #expect(restored.lastRead == nil)
    }

    private func makeStore(clock: TestClock) -> ReadingActivityStore {
        let store = ReadingActivityStore(defaults: makeDefaults(), now: { clock.now })
        store.prepareUser(7)
        return store
    }

    private func makeDefaults() -> UserDefaults {
        UserDefaults(suiteName: "reading-activity-tests-\(UUID().uuidString)")!
    }
}

private final class TestClock {
    var now: Date

    init(iso: String) {
        now = ISO8601DateFormatter().date(from: iso)!
    }

    func advance(days: Int) {
        now = Calendar(identifier: .gregorian).date(byAdding: .day, value: days, to: now)!
    }
}
