import Foundation

/// The evening reminder: off until the person turns it on, at 19:00 unless they pick another
/// time. Kept as one JSON file next to the Today snapshot.
public struct ReminderSettings: Codable, Sendable, Hashable {
    public static let defaultHour = 19
    public static let defaultMinute = 0
    static let fileName = "reminder.json"

    public var isOn: Bool
    public var hour: Int
    public var minute: Int

    public init(
        isOn: Bool = false,
        hour: Int = ReminderSettings.defaultHour,
        minute: Int = ReminderSettings.defaultMinute
    ) {
        self.isOn = isOn
        self.hour = hour
        self.minute = minute
    }

    /// The next time the reminder fires after `now`, today or tomorrow, in `calendar`'s zone.
    public func nextFire(after now: Date, calendar: Calendar = .current) -> Date? {
        let time = DateComponents(hour: hour, minute: minute)
        return calendar.nextDate(after: now, matching: time, matchingPolicy: .nextTime)
    }

    /// The settings saved in `directory`, or the defaults.
    public static func load(from directory: URL) -> ReminderSettings {
        let file = directory.appending(path: fileName)
        guard let data = try? Data(contentsOf: file) else {
            return ReminderSettings()
        }
        return (try? JSONDecoder().decode(ReminderSettings.self, from: data)) ?? ReminderSettings()
    }

    public func save(to directory: URL) throws {
        let data = try JSONEncoder().encode(self)
        try data.write(to: directory.appending(path: Self.fileName), options: .atomic)
    }
}
