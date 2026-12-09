import Foundation

/// 全局复用的日期 / 相对时间 / 字节格式化器。
///
/// `ISO8601DateFormatter` 与配置完成后只读的 `DateFormatter` 在 Foundation 中是线程安全的，
/// 这里用静态常量复用，避免列表解码与渲染时为每个日期新建格式化器（解码提速 10×～20×）。
public enum SharedFormatters {
    nonisolated(unsafe) public static let iso8601Fractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    nonisolated(unsafe) public static let iso8601: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    /// 服务端会话时间是 `yyyy-MM-dd HH:mm:ss(.SSS)` 的上海时区格式。
    nonisolated(unsafe) public static let sqlDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        return formatter
    }()

    nonisolated(unsafe) public static let sqlDateWithoutMillis: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter
    }()

    private static let relativeLock = NSLock()
    nonisolated(unsafe) private static var relativeFormatters: [Locale: RelativeDateTimeFormatter] = [:]
    nonisolated(unsafe) private static var mediumDateFormatters: [Locale: DateFormatter] = [:]

    nonisolated(unsafe) public static let fileByteCount: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.includesUnit = true
        formatter.isAdaptive = true
        return formatter
    }()

    /// `.medium` 日期 + `.short` 时间的本地化文本，按 locale 缓存。
    public static func mediumDateShortTime(_ date: Date, locale: Locale) -> String {
        relativeLock.lock()
        let formatter: DateFormatter
        if let cached = mediumDateFormatters[locale] {
            formatter = cached
        } else {
            let created = DateFormatter()
            created.locale = locale
            created.dateStyle = .medium
            created.timeStyle = .short
            mediumDateFormatters[locale] = created
            formatter = created
        }
        relativeLock.unlock()
        return formatter.string(from: date)
    }

    /// `RelativeDateTimeFormatter` 的 `locale` 在实例上是可变配置，按 locale 缓存并加锁保护。
    public static func relativeText(
        for date: Date,
        relativeTo now: Date,
        locale: Locale
    ) -> String {
        relativeLock.lock()
        let formatter: RelativeDateTimeFormatter
        if let cached = relativeFormatters[locale] {
            formatter = cached
        } else {
            let created = RelativeDateTimeFormatter()
            created.locale = locale
            created.unitsStyle = .full
            relativeFormatters[locale] = created
            formatter = created
        }
        relativeLock.unlock()
        return formatter.localizedString(for: date, relativeTo: now)
    }
}
