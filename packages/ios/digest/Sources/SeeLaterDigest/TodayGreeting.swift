import Foundation

enum TodayGreeting {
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
