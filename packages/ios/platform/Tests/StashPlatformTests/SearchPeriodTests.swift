import Foundation
import Testing
@testable import StashPlatform

/// A Gregorian calendar in UTC whose week starts on Monday.
private var calendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    calendar.firstWeekday = 2
    return calendar
}

/// Tuesday 2026-12-15, noon UTC.
private let now = Date(timeIntervalSince1970: 1_797_336_000)

private func days(_ period: SearchPeriod) -> (from: String, until: String) {
    let interval = period.interval(now: now, calendar: calendar)
    let style = Date.ISO8601FormatStyle(timeZone: calendar.timeZone).year().month().day()
    return (interval.from.formatted(style), interval.until.formatted(style))
}

struct SearchPeriodTests {
    @Test func dayPeriods() {
        #expect(days(.today) == ("2026-12-15", "2026-12-16"))
        #expect(days(.yesterday) == ("2026-12-14", "2026-12-15"))
    }

    @Test func weekPeriodsRunFromMonday() {
        #expect(days(.thisWeek) == ("2026-12-14", "2026-12-21"))
        #expect(days(.lastWeek) == ("2026-12-07", "2026-12-14"))
        #expect(days(.pastWeek) == ("2026-12-09", "2026-12-16"))
    }

    @Test func monthAndYearPeriods() {
        #expect(days(.thisMonth) == ("2026-12-01", "2027-01-01"))
        #expect(days(.lastMonth) == ("2026-11-01", "2026-12-01"))
        #expect(days(.pastMonth) == ("2026-11-16", "2026-12-16"))
        #expect(days(.thisYear) == ("2026-01-01", "2027-01-01"))
        #expect(days(.lastYear) == ("2025-01-01", "2026-01-01"))
    }
}
