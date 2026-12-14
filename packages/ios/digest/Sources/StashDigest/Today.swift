import Foundation
import StashAPI

/// What Today shows: a few links picked for today and how many came in since yesterday. Codable,
/// because it is also the snapshot the widget and the reminder read from the App Group.
public struct Today: Codable, Sendable, Hashable {
    /// Few enough to read in an evening, as many as a medium widget lists.
    public static let pickLimit = 3
    /// "New since yesterday" counts the links saved in the last day.
    static let newWindow: TimeInterval = 24 * 60 * 60

    public let picks: [TodayPick]
    /// Links saved in the last 24 hours that are not done.
    public let newSinceYesterday: Int
    /// When this was put together: the snapshot's age, shown when offline.
    public let takenAt: Date

    public init(picks: [TodayPick], newSinceYesterday: Int, takenAt: Date) {
        self.picks = picks
        self.newSinceYesterday = newSinceYesterday
        self.takenAt = takenAt
    }

    public var isEmpty: Bool {
        picks.isEmpty
    }

    /// The picks' rough reading time, in minutes.
    public var minutes: Int {
        picks.map(\.minutes).reduce(0, +)
    }

    /// "3 new since yesterday", or `nil` when nothing came in.
    public var newLine: String? {
        switch newSinceYesterday {
        case 0:
            nil
        case 1:
            "1 new since yesterday"
        default:
            "\(newSinceYesterday) new since yesterday"
        }
    }

    /// Whether `pick` was saved in the day before this was put together: the picks that the
    /// "new since yesterday" count is about.
    public func isNewSinceYesterday(_ pick: TodayPick) -> Bool {
        pick.savedAt >= takenAt.addingTimeInterval(-Self.newWindow)
    }

    /// The line under Today's title: "3 links · about 16 min · 2 new since yesterday". Empty,
    /// it is only the new count, or nothing.
    public var subtitle: String {
        var parts: [String] = []
        if !isEmpty {
            let links = picks.count == 1 ? "1 link" : "\(picks.count) links"
            parts.append("\(links) · about \(minutes) min")
        }
        if let newLine {
            parts.append(newLine)
        }
        return parts.joined(separator: " · ")
    }

    /// Picks the links for today. The digest's highlights come first, in its order, as long as
    /// they are not done and still exist (`current` holds them as they are now). Free places go
    /// to the Inbox (`inbox`, newest first, none done): unopened links before opened ones, and
    /// links with a summary before those without, as the digest ranks its highlights.
    public static func make(
        digest: Digest?,
        current: [Link],
        inbox: [Link],
        now: Date
    ) -> Today {
        let byID = Dictionary(current.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var picks: [TodayPick] = []
        for highlight in digest?.highlights ?? [] {
            guard let link = byID[highlight.linkId], link.status != .done else {
                continue
            }
            picks.append(TodayPick(link: link, digestSummary: highlight.summary))
        }
        let ranked = inbox.enumerated().sorted { left, right in
            let leftRank = rank(left.element)
            let rightRank = rank(right.element)
            return leftRank == rightRank ? left.offset < right.offset : leftRank < rightRank
        }
        for (_, link) in ranked where link.status != .done {
            guard !picks.contains(where: { $0.id == link.id }) else {
                continue
            }
            picks.append(TodayPick(link: link))
        }
        let since = now.addingTimeInterval(-newWindow)
        let newCount = inbox.filter { $0.status != .done && $0.createdAt >= since }.count
        return Today(
            picks: Array(picks.prefix(pickLimit)),
            newSinceYesterday: newCount,
            takenAt: now
        )
    }

    /// The digest's highlight rank: unread first, then those with a summary.
    private static func rank(_ link: Link) -> Int {
        let unread = link.status == .new ? 0 : 2
        let summarized = link.summary?.isEmpty == false ? 0 : 1
        return unread + summarized
    }
}
