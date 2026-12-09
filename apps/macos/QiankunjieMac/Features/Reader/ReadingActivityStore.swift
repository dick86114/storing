import AppKit
import Foundation
import Observation

/// 本地阅读轨迹。服务端列表没有读/未读字段，侧栏“今日阅历”、未读金点和欢迎页续读卡
/// 都由这台机器的本地记录推导，不写回账号数据。
@MainActor
@Observable
final class ReadingActivityStore {
    struct LastRead: Codable, Equatable, Sendable {
        var articleID: Int
        var title: String
        var coverURL: String?
        var progress: Double
        var readAt: Date
    }

    private(set) var readArticleIDs: Set<Int> = []
    private(set) var readDays: [String: Set<Int>] = [:]
    private(set) var lastRead: LastRead?

    private let defaults: UserDefaults
    private let now: () -> Date
    private let calendar: Calendar
    private var userID: Int?
    @ObservationIgnored private var persistTask: Task<Void, Never>?
    @ObservationIgnored private var activityObservers: [NSObjectProtocol] = []

    init(
        defaults: UserDefaults = .standard,
        now: @escaping () -> Date = Date.init,
        calendar: Calendar = .current
    ) {
        self.defaults = defaults
        self.now = now
        self.calendar = calendar
        load()

        // 防抖落盘期间失焦 / 退出，必须先把最后进度写回。
        for name in [
            NSApplication.willResignActiveNotification,
            NSApplication.willTerminateNotification,
        ] {
            activityObservers.append(
                NotificationCenter.default.addObserver(
                    forName: name,
                    object: nil,
                    queue: .main
                ) { [weak self] _ in
                    MainActor.assumeIsolated { self?.flushLastRead() }
                }
            )
        }
    }

    isolated deinit {
        persistTask?.cancel()
        for observer in activityObservers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    func prepareUser(_ userID: Int?) {
        guard userID != self.userID else { return }
        self.userID = userID
        load()
    }

    func markRead(articleID: Int) {
        readArticleIDs.insert(articleID)
        let key = dayKey(for: now())
        readDays[key, default: []].insert(articleID)
        persist()
    }

    func isRead(_ articleID: Int) -> Bool {
        readArticleIDs.contains(articleID)
    }

    func recordLastRead(
        articleID: Int,
        title: String,
        coverURL: String?,
        progress: Double
    ) {
        lastRead = LastRead(
            articleID: articleID,
            title: title,
            coverURL: coverURL,
            progress: min(1, max(0, progress)),
            readAt: now()
        )
        persistLastReadDebounced()
    }

    /// 滚动时进度消息很密集，1.5 秒静默后再落盘，避免每 2% 都同步写 UserDefaults。
    private func persistLastReadDebounced() {
        persistTask?.cancel()
        persistTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(1500))
            guard let self, !Task.isCancelled else { return }
            self.persistTask = nil
            self.persistLastRead()
        }
    }

    /// 失焦 / 关闭阅读器 / 退出前立即落盘未写入的续读进度。
    func flushLastRead() {
        persistTask?.cancel()
        persistTask = nil
        persistLastRead()
    }

    func updateProgress(
        articleID: Int,
        progress: Double,
        title: String,
        coverURL: String?
    ) {
        let clamped = min(1, max(0, progress))
        guard clamped >= 0.02 || lastRead?.articleID == articleID else { return }
        recordLastRead(
            articleID: articleID,
            title: title,
            coverURL: coverURL,
            progress: clamped
        )
    }

    var todayReadCount: Int {
        readDays[dayKey(for: now())]?.count ?? 0
    }

    var streakDays: Int {
        Self.streakDays(
            dayKeys: Set(readDays.filter { !$0.value.isEmpty }.keys),
            today: now(),
            calendar: calendar
        )
    }

    /// 从今天（今天还没读则从昨天）向前数连续有阅读记录的天数。
    static func streakDays(
        dayKeys: Set<String>,
        today: Date,
        calendar: Calendar = .current
    ) -> Int {
        guard !dayKeys.isEmpty else { return 0 }
        var cursor = calendar.startOfDay(for: today)
        if !dayKeys.contains(dayKey(for: cursor, calendar: calendar)) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: cursor) else {
                return 0
            }
            cursor = yesterday
        }

        var streak = 0
        while dayKeys.contains(dayKey(for: cursor, calendar: calendar)) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else {
                break
            }
            cursor = previous
        }
        return streak
    }

    /// UI Lab 专用：写入确定性的阅读轨迹，不读写真实账号数据。
    func seed(
        readArticleIDs: Set<Int>,
        readDays: [String: Set<Int>] = [:],
        lastRead: LastRead? = nil
    ) {
        self.readArticleIDs = readArticleIDs
        self.readDays = readDays
        self.lastRead = lastRead
        persist()
    }

    private func load() {
        readArticleIDs = Set(defaults.array(forKey: key("readIDs")) as? [Int] ?? [])
        if let data = defaults.data(forKey: key("readDays")),
           let decoded = try? JSONDecoder().decode([String: [Int]].self, from: data) {
            readDays = decoded.mapValues(Set.init)
        } else {
            readDays = [:]
        }
        if let data = defaults.data(forKey: key("lastRead")),
           let decoded = try? JSONDecoder().decode(LastRead.self, from: data) {
            lastRead = decoded
        } else {
            lastRead = nil
        }
    }

    private func persist() {
        defaults.set(Array(readArticleIDs).sorted(), forKey: key("readIDs"))
        let encodedDays = readDays.mapValues { $0.sorted() }
        if let data = try? JSONEncoder().encode(encodedDays) {
            defaults.set(data, forKey: key("readDays"))
        }
    }

    private func persistLastRead() {
        guard let lastRead,
              let data = try? JSONEncoder().encode(lastRead)
        else {
            defaults.removeObject(forKey: key("lastRead"))
            return
        }
        defaults.set(data, forKey: key("lastRead"))
    }

    private func key(_ suffix: String) -> String {
        let scope = userID.map(String.init) ?? "guest"
        return "reading.activity.\(scope).\(suffix)"
    }

    private func dayKey(for date: Date) -> String {
        Self.dayKey(for: date, calendar: calendar)
    }

    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return String(
            format: "%04d-%02d-%02d",
            components.year ?? 0,
            components.month ?? 0,
            components.day ?? 0
        )
    }
}
