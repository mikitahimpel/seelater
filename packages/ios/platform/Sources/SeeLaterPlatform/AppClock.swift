import Foundation
import Synchronization

// The time the app shows (greetings, "12 minutes ago", what counts as old). Demo mode fixes it so
// store screenshots read the same at any hour; timers, animations and scheduling keep `Date()`.
public enum AppClock {
    static let demoHour = 9
    static let demoMinute = 41

    private static let fixedDate = Mutex<Date?>(nil)

    public static var now: Date {
        fixedDate.withLock { $0 } ?? Date()
    }

    public static func fix(at date: Date?) {
        fixedDate.withLock { $0 = date }
    }

    public static func demoMorning(of day: Date = Date(), calendar: Calendar = .current) -> Date {
        let morning = calendar.date(
            bySettingHour: demoHour,
            minute: demoMinute,
            second: 0,
            of: day
        )
        return morning ?? day
    }

    public static func relative(_ date: Date) -> String {
        date.formatted(Date.AnchoredRelativeFormatStyle(anchor: now, presentation: .named))
    }
}
