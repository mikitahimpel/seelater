import Foundation
import StashPlatform

/// Keeps the one pending evening notification in step with the settings and the latest Today:
/// its text counts today's picks, and there is none when the reminder is off or nothing waits.
public struct EveningReminder: Sendable {
    public static let notificationID = "evening-reminder"
    /// Set on the notification, so a tap is known to be the reminder's: it opens Today.
    public static let opensKey = "opens"
    public static let opensToday = "today"

    let notifications: any LocalNotifying

    public init(notifications: any LocalNotifying) {
        self.notifications = notifications
    }

    /// Schedules the next reminder from `today`, or cancels it. Called after every refresh of
    /// Today (app or background) and after every change of the settings.
    public func update(settings: ReminderSettings, today: Today?) async {
        guard settings.isOn, let today, let notification = Self.notification(settings, today) else {
            await notifications.cancel(id: Self.notificationID)
            return
        }
        // Not allowed (turned off in Settings since): nothing would show, so nothing is kept.
        guard await notifications.permission() == .allowed else {
            return
        }
        try? await notifications.schedule(notification)
    }

    public func cancel() async {
        await notifications.cancel(id: Self.notificationID)
    }

    /// "3 links are waiting" and "About 9 minutes of reading", or `nil` when nothing waits.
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
