import Foundation
import StashAPI

/// A set of tabs shown as one card in Open now.
public struct TabGroup: Identifiable, Sendable, Hashable {
    public let id: String
    public let name: String
    public let rows: [TabRow]
    /// Whether the name is a site (the fallback) rather than a topic the model chose.
    public let isSite: Bool
    /// The catch-all group of tabs that belong to no named group.
    public let isOther: Bool

    public var count: Int { rows.count }

    /// The distinct sites of the group's tabs, most open first, for the stacked icons.
    public var sites: [String] {
        var counts: [String: Int] = [:]
        var order: [String] = []
        for row in rows {
            let site = SiteName.registrableDomain(of: row.tab.url)
            if counts[site] == nil {
                order.append(site)
            }
            counts[site, default: 0] += 1
        }
        return order.sorted { (counts[$0] ?? 0) > (counts[$1] ?? 0) }
    }

    /// The first row of each site, to draw an icon from.
    public var siteRepresentatives: [TabRow] {
        var seen: Set<String> = []
        var result: [TabRow] = []
        for site in sites {
            if let row = rows.first(where: { SiteName.registrableDomain(of: $0.tab.url) == site }),
               seen.insert(site).inserted {
                result.append(row)
            }
        }
        return result
    }

    /// The names of the devices the tabs are on, in the order devices appear.
    public func deviceNames(in sections: [TabSection]) -> [String] {
        let present = Set(rows.map(\.deviceID))
        return sections.filter { present.contains($0.device.id) }.map(\.device.name)
    }

    /// The tabs `Close all` and `Save all` act on: a tab whose device went quiet can't be closed.
    public var closableRows: [TabRow] { rows.filter { !$0.silent } }
    public var unsavedRows: [TabRow] { rows.filter { !$0.isSaved } }
}

/// The name of a tab's site, for the grouping that needs no model.
public enum SiteName {
    /// Second-level labels that belong to a country's suffix (`com.pl`, `co.uk`), so the site is
    /// the label before them. Not the whole public suffix list: the common ones.
    private static let secondLevelLabels: Set<String> = [
        "co", "com", "org", "net", "gov", "edu", "ac", "ne", "or",
    ]

    /// `www.shop.dpd.com.pl` → `dpd.com.pl`, `cos.com` → `cos.com`. A host with no dot (an
    /// address, `localhost`) is its own site; a page that has no host is `other`.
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

/// Groups rows by site: a site with two or more tabs is a group named by its domain, the rest
/// share "Other". This is the whole grouping on a phone without the model.
public enum SiteGrouping {
    /// How many tabs a site needs to be a group of its own.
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
