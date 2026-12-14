import Foundation
import UserNotifications

/// A local notification that fires once at the next `hour`:`minute`, today or tomorrow.
public struct DailyNotification: Sendable, Equatable {
    public let id: String
    public let title: String
    public let body: String
    public let hour: Int
    public let minute: Int
    /// Handed back when the person taps it (`NotificationTap.userInfo`).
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

/// What the person said to notifications from this app.
public enum NotificationPermission: Sendable, Equatable {
    /// Never asked: asking shows the system prompt.
    case notAsked
    case allowed
    /// Turned off in Settings, or declined at the prompt: only Settings can change it.
    case denied
}

/// Local notifications only: the app schedules them itself, no push server.
public protocol LocalNotifying: Sendable {
    func permission() async -> NotificationPermission
    /// Shows the system prompt the first time, and answers what the person chose.
    func requestPermission() async -> NotificationPermission
    /// Replaces a pending notification with the same id.
    func schedule(_ notification: DailyNotification) async throws
    func cancel(id: String) async
}

/// `LocalNotifying` over `UNUserNotificationCenter`.
public struct SystemNotifications: LocalNotifying {
    public init() {}

    public func permission() async -> NotificationPermission {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return Self.permission(settings.authorizationStatus)
    }

    public func requestPermission() async -> NotificationPermission {
        let center = UNUserNotificationCenter.current()
        // A failed request leaves the status as it was, which the next line reads.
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
        // Not repeating: each refresh writes the next one with the count of that day, so a
        // reminder never repeats a stale count.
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

/// `LocalNotifying` in memory, for tests, previews and a build without notifications.
public actor RecordingNotifications: LocalNotifying {
    public private(set) var pending: [String: DailyNotification] = [:]
    public private(set) var timesAsked = 0
    private var current: NotificationPermission
    /// What the prompt answers when asked.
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
