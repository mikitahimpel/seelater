import Foundation

/// A period of time a search phrase names. The model picks one from this list and the dates are
/// worked out here: a small on-device model is poor at calendar arithmetic.
public enum SearchPeriod: String, Sendable, Equatable, CaseIterable {
    case today
    case yesterday
    case thisWeek
    case lastWeek
    case pastWeek
    case thisMonth
    case lastMonth
    case pastMonth
    case thisYear
    case lastYear

    /// How the period reads on its chip.
    public var title: String {
        switch self {
        case .today: String(localized: "today")
        case .yesterday: String(localized: "yesterday")
        case .thisWeek: String(localized: "this week")
        case .lastWeek: String(localized: "last week")
        case .pastWeek: String(localized: "past 7 days")
        case .thisMonth: String(localized: "this month")
        case .lastMonth: String(localized: "last month")
        case .pastMonth: String(localized: "past 30 days")
        case .thisYear: String(localized: "this year")
        case .lastYear: String(localized: "last year")
        }
    }

    /// The period around `now`: its first moment, and its end (exclusive).
    public func interval(now: Date, calendar: Calendar) -> (from: Date, until: Date) {
        let today = calendar.startOfDay(for: now)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? now
        switch self {
        case .today:
            return (today, tomorrow)
        case .yesterday:
            return (shifted(today, .day, -1, calendar), today)
        case .thisWeek:
            return unit(.weekOfYear, containing: now, calendar)
        case .lastWeek:
            return unit(.weekOfYear, containing: shifted(now, .weekOfYear, -1, calendar), calendar)
        case .pastWeek:
            return (shifted(today, .day, -6, calendar), tomorrow)
        case .thisMonth:
            return unit(.month, containing: now, calendar)
        case .lastMonth:
            return unit(.month, containing: shifted(now, .month, -1, calendar), calendar)
        case .pastMonth:
            return (shifted(today, .day, -29, calendar), tomorrow)
        case .thisYear:
            return unit(.year, containing: now, calendar)
        case .lastYear:
            return unit(.year, containing: shifted(now, .year, -1, calendar), calendar)
        }
    }

    private func shifted(_ date: Date, _ unit: Calendar.Component, _ value: Int, _ calendar: Calendar)
        -> Date
    {
        calendar.date(byAdding: unit, value: value, to: date) ?? date
    }

    private func unit(_ component: Calendar.Component, containing date: Date, _ calendar: Calendar)
        -> (from: Date, until: Date)
    {
        let interval = calendar.dateInterval(of: component, for: date)
        return (interval?.start ?? date, interval?.end ?? date)
    }
}
