import Foundation
import UserNotifications

public struct DailyNotification: Sendable, Equatable {
    public let id: String
    public let title: String
    public let body: String
    public let hour: Int
    public let minute: Int
    public let userInfo: [String: String]

    public init(
        id: String,
        title: String,
        body: String,
        hour: Int,
        minute: Int,
        userInfo: [String: String] = [:]
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.hour = hour
        self.minute = minute
        self.userInfo = userInfo
    }
}

public enum NotificationPermission: Sendable, Equatable {
    case notAsked
    case allowed
    case denied
}

public protocol LocalNotifying: Sendable {
    func permission() async -> NotificationPermission
    func requestPermission() async -> NotificationPermission
    func schedule(_ notification: DailyNotification) async throws
    func cancel(id: String) async
}

public struct SystemNotifications: LocalNotifying {
    public init() {}

    public func permission() async -> NotificationPermission {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return Self.permission(settings.authorizationStatus)
    }

    public func requestPermission() async -> NotificationPermission {
        let center = UNUserNotificationCenter.current()
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
        return await permission()
    }

    public func schedule(_ notification: DailyNotification) async throws {
        let content = UNMutableNotificationContent()
        content.title = notification.title
        content.body = notification.body
        content.sound = .default
        content.userInfo = notification.userInfo
        let time = DateComponents(hour: notification.hour, minute: notification.minute)
        let trigger = UNCalendarNotificationTrigger(dateMatching: time, repeats: false)
        let request = UNNotificationRequest(
            identifier: notification.id,
            content: content,
            trigger: trigger
        )
        try await UNUserNotificationCenter.current().add(request)
    }

    public func cancel(id: String) async {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }

    static func permission(_ status: UNAuthorizationStatus) -> NotificationPermission {
        switch status {
        case .notDetermined:
            .notAsked
        case .denied:
            .denied
        default:
            .allowed
        }
    }
}

public actor RecordingNotifications: LocalNotifying {
    public private(set) var pending: [String: DailyNotification] = [:]
    public private(set) var timesAsked = 0
    private var current: NotificationPermission
    private let answer: NotificationPermission

    public init(
        permission: NotificationPermission = .notAsked,
        answer: NotificationPermission = .allowed
    ) {
        self.current = permission
        self.answer = answer
    }

    public func permission() async -> NotificationPermission {
        current
    }

    public func requestPermission() async -> NotificationPermission {
        timesAsked += 1
        if current == .notAsked {
            current = answer
        }
        return current
    }

    public func schedule(_ notification: DailyNotification) async throws {
        pending[notification.id] = notification
    }

    public func cancel(id: String) async {
        pending[id] = nil
    }
}
