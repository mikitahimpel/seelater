import Foundation
import SeeLaterAPI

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

public struct TabFilter: Sendable, Equatable {
    public var olderThanTwoWeeks: Bool

    public init(olderThanTwoWeeks: Bool = false) {
        self.olderThanTwoWeeks = olderThanTwoWeeks
    }

    static let staleAfter: TimeInterval = 14 * 86_400

    public var isActive: Bool {
        olderThanTwoWeeks
    }

    func accepts(_ row: TabRow, now: Date) -> Bool {
        return !olderThanTwoWeeks || Self.isOld(row.tab, now: now)
    }

    static func isOld(_ tab: OpenTab, now: Date) -> Bool {
        guard let touched = TabGroups.lastTouched(tab) else {
            return false
        }
        return now.timeIntervalSince(touched) > staleAfter
    }
}

enum TabGroups {
    static let otherName = "Other"

    static func lastTouched(_ tab: OpenTab) -> Date? {
        tab.lastActiveAt ?? tab.openedAt
    }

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
