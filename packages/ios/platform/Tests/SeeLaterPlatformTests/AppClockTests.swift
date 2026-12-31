import Foundation
import Testing

@testable import SeeLaterPlatform

@Suite("AppClock", .serialized)
struct AppClockTests {
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Warsaw")!
        return calendar
    }()

    @Test func theDemoMorningIsNineFortyOneOnTheSameDay() {
        let lateEvening = Self.calendar.date(
            from: DateComponents(year: 2026, month: 12, day: 14, hour: 23, minute: 5)
        )!
        let morning = AppClock.demoMorning(of: lateEvening, calendar: Self.calendar)
        let parts = Self.calendar.dateComponents([.day, .hour, .minute], from: morning)
        #expect(parts.day == 14)
        #expect(parts.hour == 9)
        #expect(parts.minute == 41)
    }

    @Test func aFixedClockStaysPutAndRelativeTimesCountFromIt() {
        let fixed = Date(timeIntervalSince1970: 1_797_336_000)
        AppClock.fix(at: fixed)
        defer { AppClock.fix(at: nil) }

        #expect(AppClock.now == fixed)
        let twelveMinutesEarlier = fixed.addingTimeInterval(-12 * 60)
        #expect(AppClock.relative(twelveMinutesEarlier).contains("12"))
    }

    @Test func withoutAFixedTimeTheClockFollowsTheDevice() {
        let before = Date()
        let now = AppClock.now
        #expect(now >= before)
        #expect(now.timeIntervalSince(before) < 5)
    }
}
