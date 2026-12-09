import Foundation
import Testing
@testable import QiankunjieUpdating

// 可复现网络响应的测试替身，用于覆盖 Release 检查和下载重试。
actor MockUpdateNetwork {
    enum Response {
        case data(statusCode: Int, body: Data)
        case stream(statusCode: Int, headers: [String: String], bytes: [UInt8])
        case failure(URLError)
    }

    private var responses: [Response]
    private(set) var requests: [URLRequest] = []

    init(_ responses: [Response]) {
        self.responses = responses
    }

    func data(for request: URLRequest) async throws -> UpdateDataResponse {
        requests.append(request)
        let response = responses.removeFirst()
        guard case let .data(statusCode, body) = response else {
            if case let .failure(error) = response {
                throw error
            }
            fatalError("网络测试配置错误：此处应为普通 HTTP 数据响应")
        }
        return UpdateDataResponse(data: body, statusCode: statusCode, headers: [:])
    }

    func stream(for request: URLRequest) async throws -> UpdateStreamResponse {
        requests.append(request)
        let response = responses.removeFirst()
        switch response {
        case let .stream(statusCode, headers, bytes):
            let continuationStream = AsyncThrowingStream<UInt8, Error> { continuation in
                for byte in bytes {
                    continuation.yield(byte)
                }
                continuation.finish()
            }
            return UpdateStreamResponse(
                bytes: UpdateByteStream { continuationStream },
                statusCode: statusCode,
                headers: headers
            )
        case let .failure(error):
            throw error
        case .data:
            fatalError("网络测试配置错误：此处应为字节流响应")
        }
    }
}

extension MockUpdateNetwork: UpdateNetworkClient {}

extension AppRelease {
    static func fixture(
        tag: String = "macos-v1.3.0",
        version: String? = nil,
        assetName: String = "Qiankunjie-1.3.0-arm64.dmg",
        sha256: String? = String(repeating: "a", count: 64)
    ) -> AppRelease {
        let resolvedVersion = version ?? String(tag.dropFirst("macos-v".count))
        let downloadURL = URL(
            string: "https://github.com/dick86114/storing/releases/download/\(tag)/\(assetName)"
        )!
        return AppRelease(
            version: resolvedVersion,
            tagName: tag,
            releaseNotes: "测试更新",
            publishedAt: nil,
            assetName: assetName,
            downloadURL: downloadURL,
            checksumURL: downloadURL.appendingPathExtension("sha256"),
            sha256: sha256
        )
    }
}

@Test func onlyNewerMacOSReleaseTagsAreSelected() async throws {
    let network = MockUpdateNetwork([
        .data(
            statusCode: 200,
            body: Data("""
            [
              {"tag_name":"browser-extension-v9.9.9","assets":[]},
              {"tag_name":"macos-v1.2.0","assets":[{"name":"Qiankunjie-1.2.0-arm64.dmg","browser_download_url":"https://github.com/dick86114/storing/releases/download/macos-v1.2.0/Qiankunjie-1.2.0-arm64.dmg"}]},
              {"tag_name":"macos-v1.3.0","assets":[{"name":"Qiankunjie-1.3.0-arm64.dmg","browser_download_url":"https://github.com/dick86114/storing/releases/download/macos-v1.3.0/Qiankunjie-1.3.0-arm64.dmg"}]}
            ]
            """.utf8)
        ),
    ])
    let service = GitHubUpdateService.fixture(currentVersion: "1.2.0", network: network)

    let release = try await service.checkForUpdate()

    #expect(release?.version == "1.3.0")
}

@Test func configuredGitHubTokenAuthorizesAPIRequests() async throws {
    let network = MockUpdateNetwork([
        .data(
            statusCode: 200,
            body: Data("""
            [
              {"tag_name":"macos-v1.3.0","assets":[{"name":"Qiankunjie-1.3.0-arm64.dmg","browser_download_url":"https://github.com/dick86114/storing/releases/download/macos-v1.3.0/Qiankunjie-1.3.0-arm64.dmg"}]}
            ]
            """.utf8)
        ),
    ])
    let service = GitHubUpdateService.fixture(
        currentVersion: "1.2.0",
        network: network,
        gitHubToken: "ghp_test_token"
    )

    _ = try await service.checkForUpdate()

    let requests = await network.requests
    #expect(requests.count == 1)
    #expect(requests[0].value(forHTTPHeaderField: "Authorization") == "Bearer ghp_test_token")
}

@Test func atomFallbackNeverReceivesGitHubToken() async throws {
    let atom = """
    <feed xmlns="http://www.w3.org/2005/Atom">
      <entry>
        <id>tag:github.com,2008:Repository/1/macos-v1.3.0</id>
        <title>乾坤戒 1.3.0</title>
        <content type="html">&lt;code&gt;Qiankunjie-1.3.0-arm64.dmg&lt;/code&gt;</content>
      </entry>
    </feed>
    """
    let network = MockUpdateNetwork([
        .data(statusCode: 500, body: Data("{}".utf8)),
        .data(statusCode: 200, body: Data(atom.utf8)),
    ])
    let service = GitHubUpdateService.fixture(
        currentVersion: "1.2.0",
        network: network,
        gitHubToken: "ghp_test_token"
    )

    _ = try await service.checkForUpdate()

    let requests = await network.requests
    #expect(requests[0].value(forHTTPHeaderField: "Authorization") == "Bearer ghp_test_token")
    #expect(requests[1].value(forHTTPHeaderField: "Authorization") == nil)
}

@Test func invalidGitHubTokenShowsConfigurationErrorWithoutAtomFallback() async throws {
    let network = MockUpdateNetwork([
        .data(statusCode: 401, body: Data(#"{"message":"Bad credentials"}"#.utf8)),
    ])
    let service = GitHubUpdateService.fixture(
        currentVersion: "1.2.0",
        network: network,
        gitHubToken: "ghp_invalid_token"
    )

    await #expect(throws: UpdateServiceError.gitHubAuthenticationFailed) {
        _ = try await service.checkForUpdate()
    }

    #expect(await network.requests.count == 1)
}

@Test func updateLogIsFetchedFromExactInstalledVersionTag() async throws {
    let payload = Data("""
    {"tag_name":"macos-v1.3.0","body":"## 更新日志\\n- 修复问题"}
    """.utf8)
    let network = MockUpdateNetwork([
        .data(statusCode: 200, body: payload),
    ])
    let service = GitHubUpdateService.fixture(currentVersion: "1.3.0", network: network)

    let log = try await service.fetchUpdateLog(for: "1.3.0")

    #expect(log == "## 更新日志\n- 修复问题")
    let requests = await network.requests
    #expect(requests.count == 1)
    #expect(requests[0].url?.absoluteString == "https://api.github.com/repos/dick86114/storing/releases/tags/macos-v1.3.0")
}

@Test func updateLogFallsBackToAtomWhenGitHubAPIIsRateLimited() async throws {
    let atom = """
    <feed xmlns="http://www.w3.org/2005/Atom">
      <entry>
        <id>tag:github.com,2008:Repository/1/macos-v0.0.2</id>
        <title>乾坤戒 macOS v0.0.2</title>
        <updated>2026-10-01T09:02:02Z</updated>
        <content type="html">&lt;p&gt;优化一些东西&lt;/p&gt;</content>
      </entry>
    </feed>
    """
    let network = MockUpdateNetwork([
        .data(statusCode: 403, body: Data(#"{"message":"rate limit"}"#.utf8)),
        .data(statusCode: 200, body: Data(atom.utf8)),
    ])
    let service = GitHubUpdateService.fixture(currentVersion: "0.0.2", network: network)

    let log = try await service.fetchUpdateLog(for: "0.0.2")

    #expect(log == "优化一些东西")
}

@Test func atomUpdateLogPreservesHeadingAndListStructure() async throws {
    let atom = """
    <feed xmlns="http://www.w3.org/2005/Atom">
      <entry>
        <id>tag:github.com,2008:Repository/1/macos-v1.3.0</id>
        <title>乾坤戒 macOS v1.3.0</title>
        <content type="html">&lt;h2&gt;修复&lt;/h2&gt;&lt;ul&gt;&lt;li&gt;修复日志缓存&lt;/li&gt;&lt;li&gt;修复确认弹窗&lt;/li&gt;&lt;/ul&gt;</content>
      </entry>
    </feed>
    """
    let network = MockUpdateNetwork([
        .data(statusCode: 403, body: Data("{}".utf8)),
        .data(statusCode: 200, body: Data(atom.utf8)),
    ])
    let service = GitHubUpdateService.fixture(currentVersion: "1.3.0", network: network)

    let log = try await service.fetchUpdateLog(for: "1.3.0")

    #expect(log == "## 修复\n- 修复日志缓存\n- 修复确认弹窗")
}

@Test func missingUpdateLogReturnsNil() async throws {
    let atom = """
    <feed xmlns="http://www.w3.org/2005/Atom"></feed>
    """
    let network = MockUpdateNetwork([
        .data(statusCode: 404, body: Data(#"{"message":"Not Found"}"#.utf8)),
        .data(statusCode: 200, body: Data(atom.utf8)),
    ])
    let service = GitHubUpdateService.fixture(currentVersion: "1.3.0", network: network)

    #expect(try await service.fetchUpdateLog(for: "1.3.0") == nil)
}

@Test func updateLogFallsBackToAtomForServerErrorsAndNetworkFailures() async throws {
    let atom = """
    <feed xmlns="http://www.w3.org/2005/Atom">
      <entry>
        <id>tag:github.com,2008:Repository/1/macos-v1.3.0</id>
        <title>乾坤戒 macOS v1.3.0</title>
        <content type="html">&lt;p&gt;服务器错误时仍能读取日志&lt;/p&gt;</content>
      </entry>
    </feed>
    """

    for firstResponse in [
        MockUpdateNetwork.Response.data(statusCode: 500, body: Data("{}".utf8)),
        .failure(URLError(.timedOut)),
        .data(statusCode: 200, body: Data("not-json".utf8)),
    ] {
        let network = MockUpdateNetwork([
            firstResponse,
            .data(statusCode: 200, body: Data(atom.utf8)),
        ])
        let service = GitHubUpdateService.fixture(currentVersion: "1.3.0", network: network)

        let log = try await service.fetchUpdateLog(for: "1.3.0")

        #expect(log == "服务器错误时仍能读取日志")
    }
}

@Test func githubAPIFailureFallsBackToAtomFeed() async throws {
    let atom = """
    <feed xmlns="http://www.w3.org/2005/Atom">
      <entry>
        <id>tag:github.com,2008:Repository/1/macos-v1.3.0</id>
        <title>乾坤戒 1.3.0</title>
        <content type="html">&lt;code&gt;Qiankunjie-1.3.0-arm64.dmg&lt;/code&gt;</content>
      </entry>
      <entry>
        <id>tag:github.com,2008:Repository/1/browser-extension-v9.9.9</id>
        <title>浏览器扩展</title>
        <content type="html"></content>
      </entry>
    </feed>
    """
    let network = MockUpdateNetwork([
        .data(statusCode: 403, body: Data("{}".utf8)),
        .data(statusCode: 200, body: Data(atom.utf8)),
    ])
    let service = GitHubUpdateService.fixture(currentVersion: "1.2.0", network: network)

    let release = try await service.checkForUpdate()

    #expect(release?.version == "1.3.0")
    #expect(release?.assetName == "Qiankunjie-1.3.0-arm64.dmg")
    #expect(release?.checksumURL?.absoluteString.hasSuffix(".sha256") == true)
}

@Test func prereleaseAndMalformedMacOSReleaseTagsAreRejected() async throws {
    let network = MockUpdateNetwork([
        .data(
            statusCode: 200,
            body: Data("""
            [
              {"tag_name":"macos-v1.4.0-rc.1","assets":[{"name":"rc.dmg","browser_download_url":"https://github.com/dick86114/storing/releases/download/macos-v1.4.0-rc.1/rc.dmg"}]},
              {"tag_name":"macos-v1.4.0-extra","assets":[{"name":"bad.dmg","browser_download_url":"https://github.com/dick86114/storing/releases/download/macos-v1.4.0-extra/bad.dmg"}]},
              {"tag_name":"macos-v1.3.0","assets":[{"name":"Qiankunjie-1.3.0-arm64.dmg","browser_download_url":"https://github.com/dick86114/storing/releases/download/macos-v1.3.0/Qiankunjie-1.3.0-arm64.dmg"}]}
            ]
            """.utf8)
        ),
    ])
    let service = GitHubUpdateService.fixture(currentVersion: "1.2.0", network: network)

    let release = try await service.checkForUpdate()

    #expect(release?.version == "1.3.0")
}

@Test func atomFallbackConstructsVersionedAssetWhenFeedOmitsAssetNames() async throws {
    let atom = """
    <feed xmlns="http://www.w3.org/2005/Atom">
      <entry>
        <id>tag:github.com,2008:Repository/1/macos-v0.0.2</id>
        <title>乾坤戒 macOS v0.0.2</title>
        <updated>2026-10-01T09:02:02Z</updated>
        <content type="html">&lt;p&gt;优化一些东西&lt;/p&gt;</content>
      </entry>
    </feed>
    """
    let network = MockUpdateNetwork([
        .data(statusCode: 403, body: Data("{}".utf8)),
        .data(statusCode: 200, body: Data(atom.utf8)),
    ])
    let service = GitHubUpdateService.fixture(currentVersion: "0.0.1", network: network)

    let release = try await service.checkForUpdate()

    #expect(release?.version == "0.0.2")
    #expect(release?.assetName == "Qiankunjie-0.0.2-arm64.dmg")
    #expect(release?.downloadURL.absoluteString.hasSuffix("/macos-v0.0.2/Qiankunjie-0.0.2-arm64.dmg") == true)
}

@Test func atomStableIDsAreAcceptedAndPrereleaseIDsRejected() async throws {
    let atom = """
    <feed xmlns="http://www.w3.org/2005/Atom">
      <entry>
        <id>tag:github.com,2008:Repository/1/macos-v1.4.0-rc.1</id>
        <title>乾坤戒 macos-v1.4.0-rc.1</title>
        <content type="html">&lt;code&gt;rc.dmg&lt;/code&gt;</content>
      </entry>
      <entry>
        <id>tag:github.com,2008:Repository/1/macos-v1.3.0</id>
        <title>乾坤戒 1.3.0</title>
        <content type="html">&lt;code&gt;Qiankunjie-1.3.0-arm64.dmg&lt;/code&gt;</content>
      </entry>
    </feed>
    """
    let network = MockUpdateNetwork([
        .data(statusCode: 403, body: Data("{}".utf8)),
        .data(statusCode: 200, body: Data(atom.utf8)),
    ])
    let service = GitHubUpdateService.fixture(currentVersion: "1.2.0", network: network)

    let release = try await service.checkForUpdate()

    #expect(release?.version == "1.3.0")
}

@Test func atomTagMustBeInIDEvenWhenTitleLooksEligible() async throws {
    let atom = """
    <feed xmlns="http://www.w3.org/2005/Atom">
      <entry>
        <id>tag:github.com,2008:Repository/1/release-unknown</id>
        <title>乾坤戒 macos-v1.3.0</title>
        <content type="html">&lt;code&gt;Qiankunjie-1.3.0-arm64.dmg&lt;/code&gt;</content>
      </entry>
    </feed>
    """
    let network = MockUpdateNetwork([
        .data(statusCode: 403, body: Data("{}".utf8)),
        .data(statusCode: 200, body: Data(atom.utf8)),
    ])
    let service = GitHubUpdateService.fixture(currentVersion: "1.2.0", network: network)

    let release = try await service.checkForUpdate()

    #expect(release == nil)
}

@Test func downloadResumesWithRangeAndRetriesAfterTimeout() async throws {
    let payload = Data((0..<64).map { UInt8($0 % 251) })
    let expectedSHA256 = SHA256HexCalculator.hex(payload)
    let cacheDirectory = FileManager.default.temporaryDirectory
        .appendingPathComponent("qiankunjie-update-resume-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
    let partialURL = cacheDirectory.appendingPathComponent("Qiankunjie-1.3.0-arm64.dmg.part")
    try payload.prefix(32).write(to: partialURL)

    let network = MockUpdateNetwork([
        .failure(URLError(.timedOut)),
        .stream(
            statusCode: 206,
            headers: ["Content-Range": "bytes 32-63/64"],
            bytes: Array(payload.suffix(32))
        ),
    ])
    let service = GitHubUpdateService.fixture(
        currentVersion: "1.2.0",
        network: network,
        mirrorBase: "https://ghfast.top",
        gitHubToken: "ghp_test_token",
        cacheDirectory: cacheDirectory,
        retryDelay: .zero
    )

    let update = try await service.download(.fixture(sha256: expectedSHA256)) { _ in }
    let downloadedData = try Data(contentsOf: update.fileURL)

    #expect(update.sha256 == expectedSHA256)
    #expect(downloadedData == payload)
    let requests = await network.requests
    #expect(requests.count == 2)
    #expect(requests[0].url?.absoluteString == "https://ghfast.top/https://github.com/dick86114/storing/releases/download/macos-v1.3.0/Qiankunjie-1.3.0-arm64.dmg")
    #expect(requests[1].value(forHTTPHeaderField: "Range") == "bytes=32-")
    #expect(requests.allSatisfy { $0.value(forHTTPHeaderField: "Authorization") == nil })
    try? FileManager.default.removeItem(at: cacheDirectory)
}

@Test func tamperedDownloadNeverProducesInstallableFile() async throws {
    let payload = Data((0..<48).map { UInt8($0) })
    let cacheDirectory = FileManager.default.temporaryDirectory
        .appendingPathComponent("qiankunjie-update-tamper-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
    let network = MockUpdateNetwork([
        .stream(statusCode: 200, headers: ["Content-Length": "48"], bytes: Array(payload)),
    ])
    let service = GitHubUpdateService.fixture(
        currentVersion: "1.2.0",
        network: network,
        cacheDirectory: cacheDirectory,
        retryDelay: .zero
    )

    await #expect(throws: UpdateServiceError.checksumMismatch) {
        _ = try await service.download(.fixture()) { _ in }
    }

    let finalURL = cacheDirectory.appendingPathComponent("Qiankunjie-1.3.0-arm64.dmg")
    let partialURL = cacheDirectory.appendingPathComponent("Qiankunjie-1.3.0-arm64.dmg.part")
    #expect(FileManager.default.fileExists(atPath: finalURL.path) == false)
    #expect(FileManager.default.fileExists(atPath: partialURL.path) == false)
    try? FileManager.default.removeItem(at: cacheDirectory)
}

@Test func invalidOrMissingContentRangeRestartsFromByteZero() async throws {
    let payload = Data((0..<64).map { UInt8(($0 + 17) % 251) })
    let expectedSHA256 = SHA256HexCalculator.hex(payload)
    let headerCases: [[String: String]] = [
        ["Content-Range": "bytes 8-63/64"],
        ["Content-Range": "not-a-content-range"],
        [:],
    ]

    for headers in headerCases {
        let cacheDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("qiankunjie-invalid-range-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        try payload.prefix(32).write(
            to: cacheDirectory.appendingPathComponent("Qiankunjie-1.3.0-arm64.dmg.part")
        )
        let network = MockUpdateNetwork([
            .stream(statusCode: 206, headers: headers, bytes: Array(payload.suffix(32))),
            .stream(statusCode: 200, headers: ["Content-Length": "64"], bytes: Array(payload)),
        ])
        let service = GitHubUpdateService.fixture(
            currentVersion: "1.2.0",
            network: network,
            cacheDirectory: cacheDirectory,
            retryDelay: .zero
        )

        let update = try await service.download(.fixture(sha256: expectedSHA256)) { _ in }

        #expect(try Data(contentsOf: update.fileURL) == payload)
        let requests = await network.requests
        #expect(requests.count == 2)
        #expect(requests[0].value(forHTTPHeaderField: "Range") == "bytes=32-")
        #expect(requests[1].value(forHTTPHeaderField: "Range") == nil)
        try? FileManager.default.removeItem(at: cacheDirectory)
    }
}

@Test func mirrorOnlyPrefixesDMGAndKeepsChecksumOnGitHub() async throws {
    let payload = Data("dmg".utf8)
    let checksumPayload = Data("\(SHA256HexCalculator.hex(payload))  Qiankunjie.dmg\n".utf8)
    let network = MockUpdateNetwork([
        .data(statusCode: 200, body: checksumPayload),
        .stream(statusCode: 200, headers: ["Content-Length": "3"], bytes: Array(payload)),
    ])
    let service = GitHubUpdateService.fixture(
        currentVersion: "1.2.0",
        network: network,
        mirrorBase: "https://ghfast.top"
    )

    _ = try await service.download(.fixture(sha256: nil)) { _ in }
    let requests = await network.requests

    #expect(requests.count == 2)
    #expect(requests[0].url?.host == "github.com")
    #expect(requests[0].url?.absoluteString.hasSuffix(".sha256") == true)
    #expect(requests[1].url?.host == "ghfast.top")
    #expect(requests[1].url?.absoluteString.hasSuffix(".dmg") == true)
}

@Test func releaseDownloadURLEscapesUntrustedTagAndAsset() throws {
    let url = try #require(
        GitHubUpdateService.releaseDownloadURL(
            tag: "macos-v1.3.0 候选[中文]",
            assetName: "乾坤戒 1.3.0 (arm64).dmg"
        )
    )

    #expect(url.host == "github.com")
    #expect(!url.absoluteString.contains(" "))
    #expect(!url.absoluteString.contains("["))
    #expect(url.absoluteString.contains("%20"))
    #expect(url.absoluteString.contains("%E4%B8%AD"))
}

@Test func releaseDownloadURLRejectsEmptyComponents() {
    #expect(GitHubUpdateService.releaseDownloadURL(tag: "", assetName: "a.dmg") == nil)
    #expect(GitHubUpdateService.releaseDownloadURL(tag: "macos-v1.0.0", assetName: "") == nil)
}

@Test func atomReleaseWithHostileTagDoesNotCrash() async throws {
    let atom = """
    <feed xmlns="http://www.w3.org/2005/Atom">
      <entry>
        <id>tag:github.com,2008:Repository/1/macos-v1.9.0</id>
        <updated>2026-12-01T00:00:00Z</updated>
        <title>1.9.0</title>
        <content type="html">&lt;a href="x"&gt;Qiankunjie-1.9.0-arm64.dmg&lt;/a&gt;</content>
      </entry>
    </feed>
    """
    let network = MockUpdateNetwork([
        .data(statusCode: 500, body: Data()),
        .data(statusCode: 200, body: Data(atom.utf8)),
    ])
    let service = GitHubUpdateService.fixture(currentVersion: "1.0.0", network: network)

    let release = try await service.checkForUpdate()

    #expect(release?.version == "1.9.0")
    #expect(release?.downloadURL.host == "github.com")
}
