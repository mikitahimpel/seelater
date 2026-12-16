import Foundation
import SeeLaterAPI

public struct TabGroup: Identifiable, Sendable, Hashable {
    public let id: String
    public let name: String
    public let rows: [TabRow]
    public let isSite: Bool
    public let isOther: Bool

    public var count: Int { rows.count }

    public func deviceNames(in sections: [TabSection]) -> [String] {
        let present = Set(rows.map(\.deviceID))
        return sections.filter { present.contains($0.device.id) }.map(\.device.name)
    }

    public var closableRows: [TabRow] { rows.filter { !$0.silent } }
    public var unsavedRows: [TabRow] { rows.filter { !$0.isSaved } }
}

public enum SiteName {
    private static let secondLevelLabels: Set<String> = [
        "co", "com", "org", "net", "gov", "edu", "ac", "ne", "or",
    ]

    public static func registrableDomain(of url: String) -> String {
        guard var host = URL(string: url)?.host()?.lowercased(), !host.isEmpty else {
            return "other"
        }
        if host.hasPrefix("www.") {
            host.removeFirst(4)
        }
        let labels = host.split(separator: ".").map(String.init)
        guard labels.count > 2, !isAddress(labels) else {
            return host
        }
        let last = labels[labels.count - 1]
        let secondLast = labels[labels.count - 2]
        let keep = last.count == 2 && secondLevelLabels.contains(secondLast) ? 3 : 2
        return labels.suffix(keep).joined(separator: ".")
    }

    private static func isAddress(_ labels: [String]) -> Bool {
        labels.allSatisfy { Int($0) != nil }
    }
}

public enum SiteGrouping {
    static let minimumTabsForGroup = 2

    public static func groups(_ rows: [TabRow]) -> [TabGroup] {
        var bySite: [String: [TabRow]] = [:]
        var order: [String] = []
        for row in rows {
            let site = SiteName.registrableDomain(of: row.tab.url)
            if bySite[site] == nil {
                order.append(site)
            }
            bySite[site, default: []].append(row)
        }
        var groups: [TabGroup] = []
        var other: [TabRow] = []
        for site in order {
            let siteRows = bySite[site] ?? []
            if siteRows.count >= minimumTabsForGroup {
                groups.append(TabGroup(
                    id: "site:\(site)", name: site, rows: siteRows, isSite: true, isOther: false
                ))
            } else {
                other.append(contentsOf: siteRows)
            }
        }
        groups.sort { $0.count > $1.count }
        if !other.isEmpty {
            groups.append(TabGroup(
                id: otherID, name: "Other", rows: other, isSite: true, isOther: true
            ))
        }
        return groups
    }

    static let otherID = "other"
}
