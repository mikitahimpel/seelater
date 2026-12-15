import Foundation
import StashAPI

/// What Open now's sections are: one per device, or one per topic (or site).
public enum TabGroupBy: String, Sendable, CaseIterable, Identifiable {
    case device
    case topic

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .device: "Device"
        case .topic: "Topic"
        }
    }
}

/// Which tabs Open now shows.
public struct TabFilter: Sendable, Equatable {
    /// Only tabs not looked at for two weeks.
    public var olderThanTwoWeeks: Bool

    public init(olderThanTwoWeeks: Bool = false) {
        self.olderThanTwoWeeks = olderThanTwoWeeks
    }

    /// A tab untouched for this long is "old".
    static let staleAfter: TimeInterval = 14 * 86_400

    public var isActive: Bool {
        olderThanTwoWeeks
    }

    func accepts(_ row: TabRow, now: Date) -> Bool {
        return !olderThanTwoWeeks || Self.isOld(row.tab, now: now)
    }

    /// A tab is old when it was last active, or else opened, more than two weeks ago. A tab with
    /// neither date is not called old: its last report is only when the device last synced.
    static func isOld(_ tab: OpenTab, now: Date) -> Bool {
        guard let touched = TabGroups.lastTouched(tab) else {
            return false
        }
        return now.timeIntervalSince(touched) > staleAfter
    }
}

/// Builds the sections of Open now.
enum TabGroups {
    static let otherName = "Other"

    /// When a tab was last active, else opened; `nil` when it says neither.
    static func lastTouched(_ tab: OpenTab) -> Date? {
        tab.lastActiveAt ?? tab.openedAt
    }

    /// One group per device that has tabs, in the board's order, each tab list newest first. A
    /// tab with no date goes after the dated ones.
    static func byDevice(sections: [TabSection], rows: [TabRow]) -> [TabGroup] {
        let rowsByDevice = Dictionary(grouping: rows, by: \.deviceID)
        return sections.compactMap { section in
            guard let deviceRows = rowsByDevice[section.device.id], !deviceRows.isEmpty else {
                return nil
            }
            return TabGroup(
                id: "device:\(section.device.id.rawValue)",
                name: section.device.name,
                rows: newestFirst(deviceRows),
                isSite: false,
                isOther: false
            )
        }
    }

    private static func newestFirst(_ rows: [TabRow]) -> [TabRow] {
        let dated = rows.filter { lastTouched($0.tab) != nil }
            .sorted { (lastTouched($0.tab) ?? .distantPast) > (lastTouched($1.tab) ?? .distantPast) }
        let undated = rows.filter { lastTouched($0.tab) == nil }
        return dated + undated
    }

    /// Rows the model named go under their topic; the rest are grouped by site. Biggest first,
    /// "Other" last.
    static func make(rows: [TabRow], topicNames: [String: String]) -> [TabGroup] {
        var named: [String: [TabRow]] = [:]
        var display: [String: String] = [:]
        var order: [String] = []
        var unnamed: [TabRow] = []
        for row in rows {
            guard let name = topicNames[row.tab.url] else {
                unnamed.append(row)
                continue
            }
            let key = name.lowercased()
            if named[key] == nil {
                order.append(key)
                display[key] = name
            }
            named[key, default: []].append(row)
        }
        var topics = order.map { key -> TabGroup in
            let name = display[key] ?? key
            let isOther = key == otherName.lowercased()
            return TabGroup(
                id: isOther ? SiteGrouping.otherID : "topic:\(key)",
                name: name,
                rows: named[key] ?? [],
                isSite: false,
                isOther: isOther
            )
        }
        topics.sort { $0.count > $1.count }
        let bySite = SiteGrouping.groups(unnamed)
        return place(topics, and: bySite)
    }

    /// Topics, then sites, then one "Other" that holds the topics' and the sites' leftovers.
    private static func place(_ topics: [TabGroup], and sites: [TabGroup]) -> [TabGroup] {
        let leftovers = (topics + sites).filter(\.isOther)
        let rest = (topics + sites).filter { !$0.isOther }
        guard !leftovers.isEmpty else {
            return rest
        }
        let other = TabGroup(
            id: SiteGrouping.otherID,
            name: otherName,
            rows: leftovers.flatMap(\.rows),
            isSite: leftovers.allSatisfy(\.isSite),
            isOther: true
        )
        return rest + [other]
    }
}
