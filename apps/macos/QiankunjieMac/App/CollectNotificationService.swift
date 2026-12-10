import Foundation
import Observation
import QiankunjieCollect
import QiankunjieCore
import UserNotifications

enum CollectNotificationEvent: String, Equatable, Hashable, Sendable {
    case completed
    case failed

    init?(job: CollectJob) {
        switch job.status {
        case "completed":
            self = .completed
        case "failed":
            self = .failed
        default:
            return nil
        }
    }
}

struct CollectNotificationRequest: Equatable, Sendable {
    let identifier: String
    let title: String
    let body: String
    let categoryIdentifier: String
    let userID: Int?
    let jobData: Data
}

protocol CollectNotificationDelivering: Sendable {
    func requestAuthorization() async throws
    func add(_ request: CollectNotificationRequest) async throws
}

@MainActor
protocol CollectNotificationObserving: AnyObject {
    func startObserving(model: CollectModel)
    func stopObserving()
}

private final class UserNotificationDelivery: CollectNotificationDelivering, @unchecked Sendable {
    func requestAuthorization() async throws {
        try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    }

    func add(_ request: CollectNotificationRequest) async throws {
        let content = UNMutableNotificationContent()
        content.title = request.title
        content.body = request.body
        content.sound = .default
        content.categoryIdentifier = request.categoryIdentifier
        content.userInfo = [
            "job": request.jobData,
            "userID": request.userID ?? NSNull(),
        ]

        try await UNUserNotificationCenter.current().add(
            UNNotificationRequest(
                identifier: request.identifier,
                content: content,
                trigger: nil
            )
        )
    }
}

@MainActor
final class CollectNotificationService: NSObject, CollectNotificationObserving, UNUserNotificationCenterDelegate, @unchecked Sendable {
    private let delivery: any CollectNotificationDelivering
    private let onOpenArticle: @MainActor (CollectJob) -> Void
    private let onOpenTaskList: @MainActor () -> Void
    private var announcedNotifications = Set<AnnouncedNotification>()
    private var observationTask: Task<Void, Never>?
    private var activeObservationResume: ObservationResumeOnce?
    private var currentUserID: Int?
    private weak var observedModel: CollectModel?

    private struct AnnouncedNotification: Hashable, Sendable {
        let jobID: Int
        let event: CollectNotificationEvent
    }

    init(
        delivery: any CollectNotificationDelivering = UserNotificationDelivery(),
        currentUserID: Int? = nil,
        onOpenArticle: @escaping @MainActor (CollectJob) -> Void,
        onOpenTaskList: @escaping @MainActor () -> Void
    ) {
        self.delivery = delivery
        self.currentUserID = currentUserID
        self.onOpenArticle = onOpenArticle
        self.onOpenTaskList = onOpenTaskList
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    func startObserving(model: CollectModel) {
        stopObserving()
        observedModel = model
        currentUserID = model.userID

        // 事件驱动：只在采集任务 / 当前任务 / 加载态 / 账号变化时唤醒，
        // 空闲时不再每秒轮询，让系统恢复正常 App Nap。
        observationTask = Task { [weak self, weak model] in
            guard let self, let model else { return }
            var hasBaseline = false
            var observedUserID = model.userID

            while !Task.isCancelled {
                if observedUserID != model.userID {
                    observedUserID = model.userID
                    self.currentUserID = model.userID
                    self.announcedNotifications.removeAll()
                    hasBaseline = false
                }

                if !model.isLoadingJobs {
                    let jobs = Self.snapshotJobs(of: model)
                    if hasBaseline {
                        await self.synchronizeJobs(jobs, userID: model.userID)
                    } else {
                        self.prepareExistingJobs(jobs)
                        hasBaseline = true
                    }
                }

                await self.waitForModelChange(model)
            }
        }
    }

    private static func snapshotJobs(of model: CollectModel) -> [CollectJob] {
        [model.currentJob].compactMap { $0 } + model.jobs
    }

    private func waitForModelChange(_ model: CollectModel) async {
        await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                let resumeOnce = ObservationResumeOnce(continuation)
                activeObservationResume = resumeOnce
                withObservationTracking {
                    _ = model.jobs
                    _ = model.currentJob
                    _ = model.isLoadingJobs
                    _ = model.userID
                } onChange: {
                    resumeOnce.resume()
                }
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                self?.activeObservationResume?.resume()
            }
        }
        activeObservationResume = nil
        // onChange 在属性 willSet 阶段触发，让出一次让新值真正落地后再读取。
        await Task.yield()
    }

    func stopObserving() {
        observationTask?.cancel()
        observationTask = nil
        // 取消后唤醒正在等待下一次变化的续体，否则任务会悬挂到模型下一次变更。
        activeObservationResume?.resume()
        activeObservationResume = nil
        observedModel = nil
        currentUserID = nil
    }

    func prepareExistingJobs(_ jobs: [CollectJob]) {
        for job in jobs {
            if let event = CollectNotificationEvent(job: job) {
                announcedNotifications.insert(
                    AnnouncedNotification(jobID: job.id, event: event)
                )
            } else {
                removeAnnouncedNotifications(jobID: job.id)
            }
        }
    }

    func synchronizeJobs(
        _ jobs: [CollectJob],
        userID: Int? = nil
    ) async {
        for job in jobs {
            guard let event = CollectNotificationEvent(job: job) else {
                removeAnnouncedNotifications(jobID: job.id)
                continue
            }

            let key = AnnouncedNotification(jobID: job.id, event: event)
            guard !announcedNotifications.contains(key) else { continue }

            await notify(job: job, userID: userID)
            announcedNotifications.insert(key)
        }
    }

    func notify(job: CollectJob, userID: Int? = nil) async {
        guard let event = CollectNotificationEvent(job: job) else { return }

        do {
            try await delivery.requestAuthorization()
            try await delivery.add(
                Self.request(job: job, event: event, userID: userID)
            )
        } catch {
            // 通知权限或系统投递失败不阻断任务轮询。
        }
    }

    func handleNotificationActivation(
        job: CollectJob,
        userID: Int? = nil
    ) async {
        let activeUserID = observedModel?.userID ?? currentUserID
        guard userID == activeUserID else { return }

        switch CollectNotificationEvent(job: job) {
        case .completed:
            onOpenArticle(job)
        case .failed:
            onOpenTaskList()
        case nil:
            break
        }
    }

    nonisolated func foregroundPresentationOptions() -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let userInfo = response.notification.request.content.userInfo
        guard
            let jobData = userInfo["job"] as? Data,
            let job = try? JSONDecoder.qiankunjie.decode(CollectJob.self, from: jobData)
        else { return }
        let notificationUserID = userInfo["userID"] as? Int

        await handleNotificationActivation(
            job: job,
            userID: notificationUserID
        )
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        foregroundPresentationOptions()
    }

    private static func request(
        job: CollectJob,
        event: CollectNotificationEvent,
        userID: Int?
    ) -> CollectNotificationRequest {
        CollectNotificationRequest(
            identifier: "collect-job-\(job.id)-\(event.rawValue)",
            title: event == .completed ? "采集完成" : "采集失败",
            body: event == .completed
                ? job.title ?? job.url
                : job.errorSummary ?? job.error ?? "请查看任务详情",
            categoryIdentifier: event == .completed ? "collect.completed" : "collect.failed",
            userID: userID,
            jobData: (try? Self.encoded(job)) ?? Data()
        )
    }

    private func removeAnnouncedNotifications(jobID: Int) {
        announcedNotifications = Set(
            announcedNotifications.filter { $0.jobID != jobID }
        )
    }

    private static func encoded(_ job: CollectJob) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(job)
    }
}

/// `withObservationTracking` 的 onChange 与取消处理可能同时到达，保证续体只 resume 一次。
final class ObservationResumeOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Void, Never>?

    init(_ continuation: CheckedContinuation<Void, Never>) {
        self.continuation = continuation
    }

    func resume() {
        lock.lock()
        let continuation = self.continuation
        self.continuation = nil
        lock.unlock()
        continuation?.resume()
    }
}
