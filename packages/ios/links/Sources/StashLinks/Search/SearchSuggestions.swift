import Foundation
import StashAPI

/// What Search offers before anything is typed, picked from the links already loaded (the api
/// has no tags endpoint): the person's most used tags, the newest saves and a few old ones that
/// were never opened.
public struct SearchSuggestions: Sendable, Equatable {
    public static let tagLimit = 10
    public static let recentLimit = 8
    public static let rediscoverLimit = 2
    /// A link younger than this is not "forgotten" yet.
    public static let forgottenAfter: TimeInterval = 2 * 24 * 60 * 60

    public let tags: [String]
    public let recentlySaved: [Link]
    public let rediscover: [Link]

    public var isEmpty: Bool {
        tags.isEmpty && recentlySaved.isEmpty && rediscover.isEmpty
    }

    /// `links` newest first, as the Inbox holds them.
    public init(links: [Link], now: Date = Date()) {
        tags = Self.topTags(in: links)
        let recent = Array(links.prefix(Self.recentLimit))
        recentlySaved = recent
        let shown = Set(recent.map(\.id))
        rediscover = Self.forgotten(in: links, excluding: shown, now: now)
    }

    /// Tags by how many links carry them, then alphabetically, spelled as first met.
    static func topTags(in links: [Link]) -> [String] {
        var counts: [String: (name: String, count: Int)] = [:]
        for tag in links.flatMap(\.tags) {
            let key = tag.lowercased()
            counts[key] = (counts[key]?.name ?? tag, (counts[key]?.count ?? 0) + 1)
        }
        let ranked = counts.values.sorted { left, right in
            if left.count != right.count {
                return left.count > right.count
            }
            return left.name.localizedStandardCompare(right.name) == .orderedAscending
        }
        return ranked.prefix(tagLimit).map(\.name)
    }

    /// The oldest links never opened (status new), at least `forgottenAfter` old.
    static func forgotten(in links: [Link], excluding shown: Set<LinkID>, now: Date) -> [Link] {
        let cutoff = now.addingTimeInterval(-forgottenAfter)
        let candidates = links.filter {
            $0.status == .new && $0.createdAt < cutoff && !shown.contains($0.id)
        }
        let oldest = candidates.sorted { $0.createdAt < $1.createdAt }
        return Array(oldest.prefix(rediscoverLimit))
    }
}
