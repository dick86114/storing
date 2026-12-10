import Foundation
import QiankunjieCore

public struct ReaderArticleCacheStatistics: Equatable, Sendable {
    public let articleCount: Int
    public let totalBytes: Int64

    public init(articleCount: Int, totalBytes: Int64) {
        self.articleCount = articleCount
        self.totalBytes = totalBytes
    }

    public static let empty = ReaderArticleCacheStatistics(
        articleCount: 0,
        totalBytes: 0
    )
}

public protocol ReaderArticleCaching: Sendable {
    func load(
        selection: ReaderSelection,
        userID: Int?
    ) async throws -> ArticleDetail?
    func save(
        _ detail: ArticleDetail,
        selection: ReaderSelection,
        userID: Int?
    ) async throws
    func remove(
        selection: ReaderSelection,
        userID: Int?
    ) async throws
    func clear() async throws
    func statistics() async throws -> ReaderArticleCacheStatistics
}

public struct EmptyReaderArticleCache: ReaderArticleCaching, Sendable {
    public init() {}

    public func load(
        selection: ReaderSelection,
        userID: Int?
    ) async throws -> ArticleDetail? {
        nil
    }

    public func save(
        _ detail: ArticleDetail,
        selection: ReaderSelection,
        userID: Int?
    ) async throws {}

    public func remove(
        selection: ReaderSelection,
        userID: Int?
    ) async throws {}

    public func clear() async throws {}

    public func statistics() async throws -> ReaderArticleCacheStatistics {
        .empty
    }
}

/// 将完整文章详情按账号和文章拆分落盘；读取时刷新访问时间，用于容量淘汰。
public actor ReaderArticleCache: ReaderArticleCaching {
    public static let defaultMaximumDiskSize: Int64 = 256 * 1024 * 1024
    public static let defaultMaximumAge: TimeInterval = 60 * 24 * 60 * 60

    private let directoryURL: URL
    private let maximumDiskSize: Int64
    private let maximumAge: TimeInterval
    private let fileManager: FileManager
    /// 最近 20 篇详情常驻内存，切阅时不再读盘 + JSON 解码。
    private var memoryCache: [String: ArticleDetail] = [:]
    private var memoryOrder: [String] = []
    private let memoryLimit = 20
    private var writesSinceTrim = 0
    private var lastTrimDate = Date.distantPast

    public init(
        directoryURL: URL? = nil,
        maximumDiskSize: Int64 = ReaderArticleCache.defaultMaximumDiskSize,
        maximumAge: TimeInterval = ReaderArticleCache.defaultMaximumAge,
        fileManager: FileManager = .default
    ) {
        self.directoryURL = directoryURL ?? Self.defaultDirectory(fileManager: fileManager)
        self.maximumDiskSize = max(0, maximumDiskSize)
        self.maximumAge = max(0, maximumAge)
        self.fileManager = fileManager
    }

    public func load(
        selection: ReaderSelection,
        userID: Int?
    ) async throws -> ArticleDetail? {
        let fileURL = cacheFileURL(selection: selection, userID: userID)
        let key = fileURL.lastPathComponent
        if let memory = memoryCache[key], isSameArticle(memory, selection: selection) {
            // 内存命中也要遵守磁盘存在性与过期时间。
            if !fileManager.fileExists(atPath: fileURL.path) {
                removeMemory(key)
            } else if maximumAge > 0,
               let modifiedAt = try? fileURL.resourceValues(
                   forKeys: [.contentModificationDateKey]
               ).contentModificationDate,
               Date().timeIntervalSince(modifiedAt) > maximumAge {
                removeMemory(key)
            } else {
                touchMemory(key)
                return memory
            }
        }
        guard fileManager.fileExists(atPath: fileURL.path) else {
            return nil
        }

        let values = try? fileURL.resourceValues(forKeys: [.contentModificationDateKey])
        if
            maximumAge > 0,
            let modifiedAt = values?.contentModificationDate,
            Date().timeIntervalSince(modifiedAt) > maximumAge
        {
            removeMemory(key)
            try? fileManager.removeItem(at: fileURL)
            return nil
        }

        do {
            let data = try Data(contentsOf: fileURL)
            let detail = try JSONDecoder.qiankunjie.decode(ArticleDetail.self, from: data)
            guard isSameArticle(detail, selection: selection) else {
                removeMemory(key)
                try? fileManager.removeItem(at: fileURL)
                return nil
            }
            try? fileManager.setAttributes(
                [.modificationDate: Date()],
                ofItemAtPath: fileURL.path
            )
            storeMemory(detail, key: key)
            return detail
        } catch {
            removeMemory(key)
            try? fileManager.removeItem(at: fileURL)
            return nil
        }
    }

    private func storeMemory(_ detail: ArticleDetail, key: String) {
        memoryCache[key] = detail
        touchMemory(key)
        while memoryOrder.count > memoryLimit {
            let evicted = memoryOrder.removeFirst()
            memoryCache.removeValue(forKey: evicted)
        }
    }

    private func touchMemory(_ key: String) {
        memoryOrder.removeAll { $0 == key }
        memoryOrder.append(key)
    }

    private func removeMemory(_ key: String) {
        memoryCache.removeValue(forKey: key)
        memoryOrder.removeAll { $0 == key }
    }

    public func save(
        _ detail: ArticleDetail,
        selection: ReaderSelection,
        userID: Int?
    ) async throws {
        try ensureDirectoryExists()
        let data = try JSONEncoder.qiankunjie.encode(detail)
        let fileURL = cacheFileURL(selection: selection, userID: userID)
        try data.write(
            to: fileURL,
            options: .atomic
        )
        let key = fileURL.lastPathComponent
        // 超容量写入立即裁剪；常规写入每 10 次或 10 分钟才扫描一次目录。
        writesSinceTrim += 1
        let oversized = Int64(data.count) > maximumDiskSize
        if oversized || writesSinceTrim >= 10 || Date().timeIntervalSince(lastTrimDate) > 600 {
            writesSinceTrim = 0
            lastTrimDate = Date()
            try trimIfNeeded()
        }
        if fileManager.fileExists(atPath: fileURL.path) {
            storeMemory(detail, key: key)
        } else {
            removeMemory(key)
        }
    }

    public func remove(
        selection: ReaderSelection,
        userID: Int?
    ) async throws {
        let fileURL = cacheFileURL(selection: selection, userID: userID)
        removeMemory(fileURL.lastPathComponent)
        guard fileManager.fileExists(atPath: fileURL.path) else {
            return
        }
        try fileManager.removeItem(at: fileURL)
    }

    public func clear() async throws {
        memoryCache.removeAll()
        memoryOrder.removeAll()
        guard fileManager.fileExists(atPath: directoryURL.path) else {
            return
        }
        let files = try cacheFiles()
        for file in files {
            try? fileManager.removeItem(at: file.url)
        }
    }

    public func statistics() async throws -> ReaderArticleCacheStatistics {
        guard fileManager.fileExists(atPath: directoryURL.path) else {
            return .empty
        }
        try trimIfNeeded()
        let files = try cacheFiles()
        return ReaderArticleCacheStatistics(
            articleCount: files.count,
            totalBytes: files.reduce(0) { $0 + $1.byteCount }
        )
    }

    private func cacheFileURL(
        selection: ReaderSelection,
        userID: Int?
    ) -> URL {
        let scope = selection.isGuest
            ? "guest"
            : "user-\(userID.map(String.init) ?? "anonymous")"
        return directoryURL.appendingPathComponent(
            "v1-\(scope)-article-\(selection.articleID).json"
        )
    }

    /// 文章 ID 可能被数据库复用；创建时间不同意味着本地正文属于另一篇文章。
    /// 列表与详情接口可能对毫秒进行不同精度截断，因此同一秒内视为同一篇文章。
    /// 列表未提供创建时间时，保持旧缓存的向后兼容，不额外阻断命中。
    private func isSameArticle(
        _ detail: ArticleDetail,
        selection: ReaderSelection
    ) -> Bool {
        guard let expectedCreatedAt = selection.expectedCreatedAt else {
            return true
        }
        guard let createdAt = detail.createdAt else {
            return false
        }
        return abs(createdAt.timeIntervalSince(expectedCreatedAt)) < 1
    }

    private func ensureDirectoryExists() throws {
        try fileManager.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true
        )
    }

    private func cacheFiles() throws -> [CacheFile] {
        let urls = try fileManager.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: [
                .contentModificationDateKey,
                .fileSizeKey,
                .isRegularFileKey,
            ],
            options: [.skipsHiddenFiles]
        )

        return urls.compactMap { url in
            guard url.pathExtension == "json" else {
                return nil
            }
            guard let values = try? url.resourceValues(
                forKeys: [
                    .contentModificationDateKey,
                    .fileSizeKey,
                    .isRegularFileKey,
                ]
            ) else {
                return nil
            }
            guard values.isRegularFile == true else {
                return nil
            }
            return CacheFile(
                url: url,
                byteCount: Int64(values.fileSize ?? 0),
                modifiedAt: values.contentModificationDate ?? .distantPast
            )
        }
    }

    private func trimIfNeeded() throws {
        var files = try cacheFiles()
        let expirationDate = Date().addingTimeInterval(-maximumAge)

        if maximumAge > 0 {
            let expired = files.filter { $0.modifiedAt < expirationDate }
            for file in expired {
                try? fileManager.removeItem(at: file.url)
            }
            files.removeAll { $0.modifiedAt < expirationDate }
        }

        var totalBytes = files.reduce(0) { $0 + $1.byteCount }
        guard totalBytes > maximumDiskSize else {
            return
        }

        for file in files.sorted(by: { $0.modifiedAt < $1.modifiedAt }) {
            guard totalBytes > maximumDiskSize else {
                break
            }
            try? fileManager.removeItem(at: file.url)
            totalBytes -= file.byteCount
        }
    }

    private static func defaultDirectory(
        fileManager: FileManager
    ) -> URL {
        let caches = fileManager.urls(
            for: .cachesDirectory,
            in: .userDomainMask
        ).first ?? fileManager.temporaryDirectory
        return caches
            .appendingPathComponent("Storing", isDirectory: true)
            .appendingPathComponent("ReaderArticles", isDirectory: true)
    }
}

private struct CacheFile {
    let url: URL
    let byteCount: Int64
    let modifiedAt: Date
}
