import Foundation
import Observation
import SeeLaterPlatform

@MainActor
@Observable
public final class ReminderModel {
    public private(set) var settings: ReminderSettings
    public private(set) var isBlocked = false

    @ObservationIgnored private let notifications: any LocalNotifying
    @ObservationIgnored private let reminder: EveningReminder
    @ObservationIgnored private let directory: URL?
    @ObservationIgnored private let latestToday: @MainActor () -> Today?

    public init(
        notifications: any LocalNotifying,
        directory: URL?,
        latestToday: @escaping @MainActor () -> Today?
    ) {
        self.notifications = notifications
        self.reminder = EveningReminder(notifications: notifications)
        self.directory = directory
        self.latestToday = latestToday
        self.settings = directory.map(ReminderSettings.load(from:)) ?? ReminderSettings()
    }

    public var time: Date {
        let date = Calendar.current.date(
            bySettingHour: settings.hour,
            minute: settings.minute,
            second: 0,
            of: AppClock.now
        )
        return date ?? AppClock.now
    }

    public func checkPermission() async {
        let permission = await notifications.permission()
        isBlocked = settings.isOn && permission == .denied
    }

    public func setOn(_ isOn: Bool) async {
        guard isOn else {
            settings.isOn = false
            isBlocked = false
            await persistAndSchedule()
            return
        }
        settings.isOn = true
        let permission = await notifications.requestPermission()
        isBlocked = permission == .denied
        await persistAndSchedule()
    }

    public func setTime(_ date: Date) async {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        settings.hour = parts.hour ?? ReminderSettings.defaultHour
        settings.minute = parts.minute ?? ReminderSettings.defaultMinute
        await persistAndSchedule()
    }

    private func persistAndSchedule() async {
        if let directory {
            try? settings.save(to: directory)
        }
        await reminder.update(settings: settings, today: latestToday())
    }
}
