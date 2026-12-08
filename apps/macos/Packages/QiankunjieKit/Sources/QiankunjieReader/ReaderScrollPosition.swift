import Foundation

/// 阅读位置只保存轻量滚动偏移，不再持久化 `WKWebView.interactionState`。
///
/// 旧实现把整份会话状态归档进 UserDefaults，其中携带的原始文章 URL 会在恢复时
/// 触发一次主帧会话导航，被阅读器的外链策略误判为用户点击。改用纯数值后，
/// WebKit 不会再发起任何隐式导航，同时也不依赖闭源归档格式。
public struct ReaderScrollPosition: Codable, Equatable, Sendable {
    public let scrollY: Double
    public let scrollRatio: Double

    public init(scrollY: Double, scrollRatio: Double) {
        self.scrollY = scrollY
        self.scrollRatio = scrollRatio
    }

    /// 当前存储层仍以 `Data` 承载阅读位置，这里统一负责 JSON 编解码。
    public func encoded() -> Data? {
        try? JSONEncoder().encode(self)
    }

    /// 旧版本缓存的是 `NSKeyedArchiver` 二进制，解析失败时静默忽略即可。
    public static func decode(from data: Data) -> ReaderScrollPosition? {
        try? JSONDecoder().decode(Self.self, from: data)
    }
}
