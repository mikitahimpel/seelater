import Foundation
import StashAPI

/// Which tabs Open now shows.
public struct TabFilter: Sendable, Equatable {
    /// One device's tabs, `nil` for all devices.
    public var deviceID: DeviceID?
    /// Only tabs not looked at for two weeks.
    public var olderThanTwoWeeks: Bool

    public init(deviceID: DeviceID? = nil, olderThanTwoWeeks: Bool = false) {
        self.deviceID = deviceID
        self.olderThanTwoWeeks = olderThanTwoWeeks
    }

    /// A tab untouched for this long is "old".
    static let staleAfter: TimeInterval = 14 * 86_400

    public var isActive: Bool {
        deviceID != nil || olderThanTwoWeeks
    }

    func accepts(_ row: TabRow, now: Date) -> Bool {
        if let deviceID, row.deviceID != deviceID {
            return false
        }
        return !olderThanTwoWeeks || Self.isOld(row.tab, now: now)
    }

    /// A tab is old when it was last active, or else opened, more than two weeks ago. A tab with
    /// neither date is not called old: its last report is only when the device last synced.
    static func isOld(_ tab: OpenTab, now: Date) -> Bool {
        guard let touched = tab.lastActiveAt ?? tab.openedAt else {
            return false
        }
        return now.timeIntervalSince(touched) > staleAfter
    }
}

/// Builds the sections of Open now.
enum TabGroups {
    static let otherName = "Other"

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
