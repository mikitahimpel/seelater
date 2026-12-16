import Foundation
import SeeLaterAPI

public struct Today: Codable, Sendable, Hashable {
    public static let pickLimit = 3
    static let newWindow: TimeInterval = 24 * 60 * 60

    public let picks: [TodayPick]
    public let newSinceYesterday: Int
    public let takenAt: Date
    public let finished: Int

    public init(picks: [TodayPick], newSinceYesterday: Int, takenAt: Date, finished: Int = 0) {
        self.picks = picks
        self.newSinceYesterday = newSinceYesterday
        self.takenAt = takenAt
        self.finished = finished
    }

    public var isEmpty: Bool {
        picks.isEmpty
    }

    public var total: Int {
        picks.count + finished
    }

    public var progress: Double {
        total == 0 ? 0 : Double(finished) / Double(total)
    }

    public var progressLine: String? {
        finished == 0 ? nil : "\(finished) of \(total) read"
    }

    public var isCaughtUp: Bool {
        picks.isEmpty && finished > 0
    }

    public func finishing(_ id: LinkID) -> Today {
        guard picks.contains(where: { $0.id == id }) else {
            return self
        }
        return Today(
            picks: picks.filter { $0.id != id },
            newSinceYesterday: newSinceYesterday,
            takenAt: takenAt,
            finished: finished + 1
        )
    }

    public func finished(carriedTo now: Date, calendar: Calendar = .current) -> Int {
        calendar.isDate(takenAt, inSameDayAs: now) ? finished : 0
    }

    public var minutes: Int {
        picks.map(\.minutes).reduce(0, +)
    }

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

    public func isNewSinceYesterday(_ pick: TodayPick) -> Bool {
        pick.savedAt >= takenAt.addingTimeInterval(-Self.newWindow)
    }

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

    public static func make(
        digest: Digest?,
        current: [Link],
        inbox: [Link],
        now: Date,
        finished: Int = 0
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
        let free = max(0, pickLimit - finished)
        return Today(
            picks: Array(picks.prefix(free)),
            newSinceYesterday: newCount,
            takenAt: now,
            finished: finished
        )
    }

    private static func rank(_ link: Link) -> Int {
        let unread = link.status == .new ? 0 : 2
        let summarized = link.summary?.isEmpty == false ? 0 : 1
        return unread + summarized
    }
}
