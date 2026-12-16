import Foundation
import SeeLaterPlatform

public struct EveningReminder: Sendable {
    public static let notificationID = "evening-reminder"
    public static let opensKey = "opens"
    public static let opensToday = "today"

    let notifications: any LocalNotifying

    public init(notifications: any LocalNotifying) {
        self.notifications = notifications
    }

    public func update(settings: ReminderSettings, today: Today?) async {
        guard settings.isOn, let today, let notification = Self.notification(settings, today) else {
            await notifications.cancel(id: Self.notificationID)
            return
        }
        guard await notifications.permission() == .allowed else {
            return
        }
        try? await notifications.schedule(notification)
    }

    public func cancel() async {
        await notifications.cancel(id: Self.notificationID)
    }

    static func notification(_ settings: ReminderSettings, _ today: Today) -> DailyNotification? {
        let count = today.picks.count
        guard count > 0 else {
            return nil
        }
        let title = count == 1 ? "1 link is waiting" : "\(count) links are waiting"
        let first = today.picks[0].title
        let body = "About \(today.minutes) minutes of reading, starting with “\(first)”."
        return DailyNotification(
            id: notificationID,
            title: title,
            body: body,
            hour: settings.hour,
            minute: settings.minute,
            userInfo: [opensKey: opensToday]
        )
    }
}
