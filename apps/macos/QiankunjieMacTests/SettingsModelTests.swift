import Foundation
import AppKit
import QiankunjieAuth
import QiankunjieCore
import QiankunjieDesignSystem
import Testing
@testable import QiankunjieMac

@MainActor
struct SettingsModelTests {
    @Test func 外观选择持久化并在重新加载时保留() throws {
        let (defaults, suiteName) = try 临时偏好存储()
        defer {
            defaults.removePersistentDomain(forName: suiteName)
        }

        let first = SettingsModel(
            authModel: 空认证模型(),
            sessionService: 模拟会话服务(),
            appearanceDefaults: defaults
        )

        first.setAppearance(.dark)

        #expect(first.appearance == .dark)
        #expect(defaults.string(forKey: SettingsModel.appearanceStorageKey) == AppearancePreference.dark.rawValue)

        let second = SettingsModel(
            authModel: 空认证模型(),
            sessionService: 模拟会话服务(),
            appearanceDefaults: defaults
        )

        #expect(second.appearance == .dark)
    }

    @Test func 切换外观会同步应用到整个应用并可撤回() throws {
        let (defaults, suiteName) = try 临时偏好存储()
        defer {
            defaults.removePersistentDomain(forName: suiteName)
            AppearanceApplier.apply(.system)
        }

        let model = SettingsModel(
            authModel: 空认证模型(),
            sessionService: 模拟会话服务(),
            appearanceDefaults: defaults
        )

        // 不再依赖主窗口的 onChange：菜单栏等入口切换时也要立即生效。
        model.setAppearance(.dark)
        #expect(NSApp.appearance?.name == .darkAqua)

        model.setAppearance(.light)
        #expect(NSApp.appearance?.name == .aqua)

        model.setAppearance(.system)
        #expect(NSApp.appearance == nil)
    }

    @Test func 应用字号和正文宽度持久化并在重新加载时保留() throws {
        let (defaults, suiteName) = try 临时偏好存储()
        defer {
            defaults.removePersistentDomain(forName: suiteName)
        }

        let first = SettingsModel(
            authModel: 空认证模型(),
            sessionService: 模拟会话服务(),
            appearanceDefaults: defaults
        )
        first.setAppFont(.large)
        first.setReaderContentWidth(.wide)

        #expect(first.appFont == .large)
        #expect(first.readerContentWidth == .wide)
        #expect(defaults.string(forKey: SettingsModel.appFontStorageKey) == AppFontPreference.large.rawValue)
        #expect(defaults.string(forKey: SettingsModel.readerContentWidthStorageKey) == ReaderContentWidthPreference.wide.rawValue)

        let second = SettingsModel(
            authModel: 空认证模型(),
            sessionService: 模拟会话服务(),
            appearanceDefaults: defaults
        )

        #expect(second.appFont == .large)
        #expect(second.readerContentWidth == .wide)
    }

    @Test func 应用字号映射到全局动态字体层级() {
        #expect(AppFontPreference.small.dynamicTypeSize == .small)
        #expect(AppFontPreference.standard.dynamicTypeSize == .medium)
        #expect(AppFontPreference.large.dynamicTypeSize == .large)
        #expect(AppFontPreference.extraLarge.dynamicTypeSize == .xLarge)

        #expect(AppFontPreference.small.uiScale == UIScalePreset.compact.scale)
        #expect(AppFontPreference.standard.uiScale == UIScalePreset.standard.scale)
        #expect(AppFontPreference.large.uiScale == UIScalePreset.large.scale)
        #expect(AppFontPreference.extraLarge.uiScale == 1.18)
        #expect(AppFontPreference.standard.uiScale == 1.0)
    }

    @Test func 双主题与阅读质感开关持久化并在重新加载时保留() throws {
        let (defaults, suiteName) = try 临时偏好存储()
        defer {
            defaults.removePersistentDomain(forName: suiteName)
            QiankunjieColors.activeThemeStyle = .classicJade
        }

        let first = SettingsModel(
            authModel: 空认证模型(),
            sessionService: 模拟会话服务(),
            appearanceDefaults: defaults
        )

        #expect(first.themeStyle == .classicJade)
        #expect(first.appearanceMode == .system)
        #expect(first.showMomentumRing)
        #expect(first.showReadingProgressBar)
        #expect(first.showAIGoldFiligree)
        #expect(first.readerMeasure == .comfortable)

        first.setThemeStyle(.obsidianGold)
        first.setShowMomentumRing(false)
        first.setShowReadingProgressBar(false)
        first.setShowAIGoldFiligree(false)
        first.setReaderMeasure(.relaxed)

        #expect(defaults.string(forKey: SettingsModel.themeStyleStorageKey) == AppThemeStyle.obsidianGold.rawValue)
        #expect(defaults.object(forKey: SettingsModel.showMomentumRingStorageKey) as? Bool == false)
        #expect(defaults.object(forKey: SettingsModel.showReadingProgressBarStorageKey) as? Bool == false)
        #expect(defaults.object(forKey: SettingsModel.showAIGoldFiligreeStorageKey) as? Bool == false)
        #expect(defaults.string(forKey: SettingsModel.readerMeasureStorageKey) == ReaderMeasurePreference.relaxed.rawValue)

        let second = SettingsModel(
            authModel: 空认证模型(),
            sessionService: 模拟会话服务(),
            appearanceDefaults: defaults
        )

        #expect(second.themeStyle == .obsidianGold)
        #expect(!second.showMomentumRing)
        #expect(!second.showReadingProgressBar)
        #expect(!second.showAIGoldFiligree)
        #expect(second.readerMeasure == .relaxed)
    }

    @Test func 会话列表加载服务返回的macOS会话() async throws {
        let authModel = 空认证模型()
        let sessions = [
            设备会话(id: "session-stale", deviceID: "device-1"),
            设备会话(id: "session-other", deviceID: "device-2"),
        ]
        let service = 模拟会话服务(sessions: sessions)
        let model = SettingsModel(
            authModel: authModel,
            sessionService: service
        )
        let loggedIn = await authModel.login(
            username: "admin",
            password: "test-only-password",
            device: AuthDevice(id: "device-1", name: "测试 Mac", appVersion: "1.0.0")
        )
        #expect(loggedIn)

        await model.loadSessions()

        #expect(model.sessions == sessions)
        #expect(model.currentSessionID == "session-current")
        #expect(model.sessionErrorMessage == nil)
        #expect(await service.loadCount == 1)
    }

    @Test func 当前会话ID缺失时刷新认证状态而不是使用设备ID() async throws {
        let store = 内存会话存储()
        let client = 可刷新认证客户端()
        let authModel = AuthModel(
            repository: AuthRepository(
                client: client,
                store: store
            )
        )
        let service = 模拟会话服务(sessions: [
            设备会话(id: "session-stale", deviceID: "device-1"),
            设备会话(id: "session-current", deviceID: "device-1"),
        ])
        let model = SettingsModel(
            authModel: authModel,
            sessionService: service
        )
        let loggedIn = await authModel.login(
            username: "admin",
            password: "test-only-password",
            device: AuthDevice(id: "device-1", name: "测试 Mac", appVersion: "1.0.0")
        )
        #expect(loggedIn)

        await model.loadSessions()

        #expect(model.currentSessionID == "session-current")
        #expect(await client.refreshCount == 1)
        #expect(await service.loadCount == 1)
    }

    @Test func 加载会话失败显示中文错误() async {
        let authModel = 空认证模型()
        let model = SettingsModel(
            authModel: authModel,
            sessionService: 模拟会话服务(loadError: AppError.network)
        )
        let loggedIn = await authModel.login(
            username: "admin",
            password: "test-only-password",
            device: AuthDevice(id: "device-1", name: "测试 Mac", appVersion: "1.0.0")
        )
        #expect(loggedIn)

        await model.loadSessions()

        #expect(model.sessions.isEmpty)
        #expect(model.sessionErrorMessage == "设备会话加载失败，请稍后重试")
    }

    @Test func 撤销当前会话后清理本地登录状态() async throws {
        let store = 内存会话存储(tokens: SessionTokens(accessToken: "", refreshToken: "refresh-token"))
        let authModel = AuthModel(
            repository: AuthRepository(
                client: 可登录认证客户端(),
                store: store
            )
        )
        let service = 模拟会话服务(sessions: [
            设备会话(id: "session-current", deviceID: "device-1"),
            设备会话(id: "session-other", deviceID: "device-2"),
        ])
        let model = SettingsModel(
            authModel: authModel,
            sessionService: service
        )
        var clearedUserState = false
        model.onUserStateCleared = {
            clearedUserState = true
        }
        let loggedIn = await authModel.login(
            username: "admin",
            password: "test-only-password",
            device: AuthDevice(id: "device-1", name: "测试 Mac", appVersion: "1.0.0")
        )
        #expect(loggedIn)
        await model.loadSessions()

        await model.revokeSession(id: "session-current")

        #expect(await service.revokeIDs == ["session-current"])
        #expect(try await store.read() == nil)
        #expect(model.authState.user == nil)
        #expect(clearedUserState)
        #expect(model.sessions.isEmpty)
    }

    @Test func 撤销同设备的旧会话不会退出当前账号() async throws {
        let store = 内存会话存储()
        let authModel = AuthModel(
            repository: AuthRepository(
                client: 可登录认证客户端(),
                store: store
            )
        )
        let currentSession = 设备会话(id: "session-current", deviceID: "device-1")
        let staleSession = 设备会话(id: "session-stale", deviceID: "device-1")
        let service = 模拟会话服务(sessions: [currentSession, staleSession])
        let model = SettingsModel(
            authModel: authModel,
            sessionService: service
        )
        var clearedUserState = false
        model.onUserStateCleared = {
            clearedUserState = true
        }
        let loggedIn = await authModel.login(
            username: "admin",
            password: "test-only-password",
            device: AuthDevice(id: "device-1", name: "测试 Mac", appVersion: "1.0.0")
        )
        #expect(loggedIn)
        await model.loadSessions()

        await model.revokeSession(id: "session-stale")

        #expect(model.currentSessionID == "session-current")
        #expect(model.sessions == [currentSession])
        #expect(model.authState.user != nil)
        #expect(try await store.read() != nil)
        #expect(!clearedUserState)
    }

    @Test func 退出登录会使进行中的会话加载失效() async throws {
        let authModel = 空认证模型()
        let currentSession = 设备会话(id: "session-current", deviceID: "device-1")
        let service = 可门控会话服务(sessions: [
            currentSession
        ])
        let model = SettingsModel(
            authModel: authModel,
            sessionService: service
        )
        let loggedIn = await authModel.login(
            username: "admin",
            password: "test-only-password",
            device: AuthDevice(id: "device-1", name: "测试 Mac", appVersion: "1.0.0")
        )
        #expect(loggedIn)
        let loadTask = Task {
            await model.loadSessions()
        }
        await service.waitForLoad()

        let logoutTask = Task {
            await model.logout()
        }
        _ = await logoutTask.value
        await service.resumeLoad(with: .failure(AppError.network))
        await loadTask.value

        #expect(model.sessions.isEmpty)
        #expect(model.currentSessionID == nil)
        #expect(model.authState.user == nil)
        #expect(!model.isLoadingSessions)
        #expect(model.sessionErrorMessage == nil)
    }

    @Test func 撤销当前会话会使进行中的会话加载失效() async throws {
        let authModel = 空认证模型()
        let currentSession = 设备会话(id: "session-current", deviceID: "device-1")
        let service = 可门控会话服务(sessions: [
            currentSession
        ])
        let model = SettingsModel(
            authModel: authModel,
            sessionService: service
        )
        var clearedUserState = false
        model.onUserStateCleared = {
            clearedUserState = true
        }
        let loggedIn = await authModel.login(
            username: "admin",
            password: "test-only-password",
            device: AuthDevice(id: "device-1", name: "测试 Mac", appVersion: "1.0.0")
        )
        #expect(loggedIn)

        let initialLoadTask = Task {
            await model.loadSessions()
        }
        await service.waitForLoad()
        await service.resumeLoad(with: .success([currentSession]))
        await initialLoadTask.value
        #expect(model.currentSessionID == "session-current")

        let loadTask = Task {
            await model.loadSessions()
        }
        await service.waitForLoad()

        let revokeTask = Task {
            await model.revokeSession(id: "session-current")
        }
        await revokeTask.value
        await service.resumeLoad(with: .failure(AppError.network))
        await loadTask.value

        #expect(model.sessions.isEmpty)
        #expect(model.currentSessionID == nil)
        #expect(model.authState.user == nil)
        #expect(clearedUserState)
        #expect(!model.isLoadingSessions)
        #expect(model.sessionErrorMessage == nil)
    }

    @Test func 退出登录清理令牌用户状态并通知外壳() async throws {
        let store = 内存会话存储(tokens: SessionTokens(accessToken: "", refreshToken: "refresh-token"))
        let authModel = AuthModel(
            repository: AuthRepository(
                client: 可登录认证客户端(),
                store: store
            )
        )
        let model = SettingsModel(
            authModel: authModel,
            sessionService: 模拟会话服务()
        )
        var clearedUserState = false
        model.onUserStateCleared = {
            clearedUserState = true
        }
        let loggedIn = await authModel.login(
            username: "admin",
            password: "test-only-password",
            device: AuthDevice(id: "device-1", name: "测试 Mac", appVersion: "1.0.0")
        )
        #expect(loggedIn)

        await model.logout()

        #expect(try await store.read() == nil)
        #expect(model.authState.user == nil)
        #expect(clearedUserState)
    }

    @Test func 退出登录必须先经过确认标志() async throws {
        let store = 内存会话存储(tokens: SessionTokens(accessToken: "", refreshToken: "refresh-token"))
        let authModel = AuthModel(
            repository: AuthRepository(
                client: 可登录认证客户端(),
                store: store
            )
        )
        let model = SettingsModel(
            authModel: authModel,
            sessionService: 模拟会话服务()
        )
        _ = await authModel.login(
            username: "admin",
            password: "test-only-password",
            device: AuthDevice(id: "device-1", name: "测试 Mac", appVersion: "1.0.0")
        )

        model.requestLogout()
        #expect(model.isLogoutConfirmationPresented)
        #expect(model.authState.user != nil)

        model.cancelLogout()
        #expect(!model.isLogoutConfirmationPresented)
        #expect(model.authState.user != nil)

        model.requestLogout()
        await model.logout()
        #expect(!model.isLogoutConfirmationPresented)
        #expect(model.authState.user == nil)
    }

    @Test func 设备会话解析服务端毫秒时间() throws {
        let json = Data("""
        {
          "id": "session-current",
          "device_id": "device-1",
          "device_name": "测试 Mac",
          "app_version": "1.0.0",
          "created_at": "2026-01-01T08:00:00.123Z",
          "last_used_at": "2026-01-02T08:00:00.456Z",
          "expires_at": "2026-04-01T08:00:00.789Z"
        }
        """.utf8)

        let session = try JSONDecoder.qiankunjie.decode(DeviceSession.self, from: json)

        #expect(session.id == "session-current")
        #expect(session.createdAt?.timeIntervalSince1970 == 1_767_254_400.123)
        #expect(session.lastUsedAt?.timeIntervalSince1970 == 1_767_340_800.456)
        #expect(session.expiresAt?.timeIntervalSince1970 == 1_775_030_400.789)
    }

    @Test func 会话路径只接受并保留安全会话标识() throws {
        #expect(
            try AuthRepositoryDeviceSessionService.encodedPath(for: "018f3d6a-8e58-7d24-9f27-5b6d0b98b7f2")
                == "macos/auth/sessions/018f3d6a-8e58-7d24-9f27-5b6d0b98b7f2"
        )
        #expect(throws: AppError.invalidInput) {
            try AuthRepositoryDeviceSessionService.encodedPath(for: "../admin")
        }
    }
}

private extension SettingsModel {
    static func fixture() -> SettingsModel {
        SettingsModel(
            authModel: 空认证模型(),
            sessionService: 模拟会话服务()
        )
    }
}

@MainActor
private func 空认证模型() -> AuthModel {
    AuthModel(
        repository: AuthRepository(
            client: 可登录认证客户端(),
            store: 内存会话存储()
        )
    )
}

private func 设备会话(
    id: String,
    deviceID: String
) -> DeviceSession {
    DeviceSession(
        id: id,
        deviceID: deviceID,
        deviceName: "测试 Mac",
        appVersion: "1.0.0",
        createdAt: Date(timeIntervalSince1970: 1_760_000_000),
        lastUsedAt: Date(timeIntervalSince1970: 1_760_000_100),
        expiresAt: Date(timeIntervalSince1970: 1_760_864_000)
    )
}

private func 临时偏好存储() throws -> (defaults: UserDefaults, suiteName: String) {
    let suiteName = "com.idickies.storing.macos.tests.\(UUID().uuidString)"
    guard let defaults = UserDefaults(suiteName: suiteName) else {
        throw NSError(
            domain: "SettingsModelTests",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: "无法创建临时偏好存储"]
        )
    }
    return (defaults, suiteName)
}

private struct 可登录认证客户端: AuthClient {
    private let loginSessionID: String

    init(loginSessionID: String = "session-current") {
        self.loginSessionID = loginSessionID
    }

    func login(
        username: String,
        password: String,
        device: AuthDevice
    ) async throws -> AuthSessionResponse {
        AuthSessionResponse(
            accessToken: "access-token",
            refreshToken: "rotated-refresh-token",
            user: AuthenticatedUser(id: 9, username: "admin", role: "admin", status: "active"),
            session: AuthSession(id: loginSessionID, expiresAt: nil)
        )
    }

    func refresh(
        refreshToken: String,
        device: AuthDevice?
    ) async throws -> AuthSessionResponse {
        throw AppError.authenticationRequired
    }
}

private actor 内存会话存储: SessionStore {
    private var tokens: SessionTokens?

    init(tokens: SessionTokens? = nil) {
        self.tokens = tokens
    }

    func read() async throws -> SessionTokens? {
        tokens
    }

    func save(_ tokens: SessionTokens) async throws {
        self.tokens = tokens
    }

    func clear() async throws {
        tokens = nil
    }
}

private actor 模拟会话服务: DeviceSessionServicing {
    private let sessions: [DeviceSession]
    private let loadError: AppError?
    private(set) var loadCount = 0
    private(set) var revokeIDs: [String] = []

    init(
        sessions: [DeviceSession] = [],
        loadError: AppError? = nil
    ) {
        self.sessions = sessions
        self.loadError = loadError
    }

    func sessions() async throws -> [DeviceSession] {
        loadCount += 1
        if let loadError {
            throw loadError
        }
        return sessions
    }

    func revoke(id: String) async throws {
        revokeIDs.append(id)
    }
}

private actor 可门控会话服务: DeviceSessionServicing {
    private let sessions: [DeviceSession]
    private var loadContinuation: CheckedContinuation<[DeviceSession], Error>?
    private(set) var loadCount = 0
    private(set) var revokeIDs: [String] = []

    init(sessions: [DeviceSession]) {
        self.sessions = sessions
    }

    func sessions() async throws -> [DeviceSession] {
        loadCount += 1
        return try await withCheckedThrowingContinuation { continuation in
            loadContinuation = continuation
        }
    }

    func revoke(id: String) async throws {
        revokeIDs.append(id)
    }

    func waitForLoad() async {
        while loadContinuation == nil {
            await Task.yield()
        }
    }

    func resumeLoad(with result: Result<[DeviceSession], Error>) {
        loadContinuation?.resume(with: result)
        loadContinuation = nil
    }
}

private actor 可刷新认证客户端: AuthClient {
    private(set) var refreshCount = 0

    func login(
        username: String,
        password: String,
        device: AuthDevice
    ) async throws -> AuthSessionResponse {
        AuthSessionResponse(
            accessToken: "access-token",
            refreshToken: String(repeating: "r", count: 48),
            user: AuthenticatedUser(id: 9, username: "admin", role: "admin", status: "active"),
            session: AuthSession(id: "", expiresAt: nil)
        )
    }

    func refresh(
        refreshToken: String,
        device: AuthDevice?
    ) async throws -> AuthSessionResponse {
        refreshCount += 1
        return AuthSessionResponse(
            accessToken: "refreshed-access-token",
            refreshToken: String(repeating: "n", count: 48),
            user: AuthenticatedUser(id: 9, username: "admin", role: "admin", status: "active"),
            session: AuthSession(id: "session-current", expiresAt: nil)
        )
    }
}
