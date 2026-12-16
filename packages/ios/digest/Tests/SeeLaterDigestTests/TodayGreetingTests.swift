import Foundation
import Testing

@testable import SeeLaterDigest

@Suite("TodayGreeting")
struct TodayGreetingTests {
    static func date(hour: Int, calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: hour))!
    }

    @Test(arguments: [
        (4, "Good evening"),
        (5, "Good morning"),
        (11, "Good morning"),
        (12, "Good afternoon"),
        (16, "Good afternoon"),
        (17, "Good evening"),
        (23, "Good evening"),
    ])
    func theGreetingFollowsTheHour(hour: Int, greeting: String) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let date = Self.date(hour: hour, calendar: calendar)
        #expect(TodayGreeting.text(at: date, calendar: calendar) == greeting)
    }
}
