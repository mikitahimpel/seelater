import Foundation

/// Today's title by the time of day: "Good morning", "Good afternoon" or "Good evening".
enum TodayGreeting {
    /// Morning runs from 5:00, afternoon from 12:00 and evening from 17:00 until 5:00 again: the
    /// late night is still evening for someone reading before bed.
    private static let morningStart = 5
    private static let afternoonStart = 12
    private static let eveningStart = 17

    static func text(at date: Date, calendar: Calendar = .current) -> String {
        let hour = calendar.component(.hour, from: date)
        if hour >= morningStart && hour < afternoonStart {
            return "Good morning"
        }
        if hour >= afternoonStart && hour < eveningStart {
            return "Good afternoon"
        }
        return "Good evening"
    }
}
