import Foundation
import SeeLaterAPI
import Testing

@testable import SeeLaterDigest

@Suite("Today")
struct TodayTests {
    static let now = Date(timeIntervalSince1970: 1_800_000_000)

    static func link(
        _ id: String,
        _ status: LinkStatus = .new,
        hoursAgo: Double = 48,
        summary: String? = "A summary.",
        type: LinkType? = .article
    ) -> Link {
        Link(
            id: LinkID(id),
            url: "https://example.com/\(id)",
            title: "Title \(id)",
            status: status,
            type: type,
            summary: summary,
            tags: [],
            createdAt: now.addingTimeInterval(-hoursAgo * 3600)
        )
    }

    static func digest(_ ids: [String]) -> Digest {
        Digest(
            periodStart: now.addingTimeInterval(-7 * 24 * 3600),
            periodEnd: now,
            generatedAt: now,
            totals: DigestTotals(saved: ids.count, seen: 0, done: 0),
            topTags: [],
            topTypes: [],
            highlights: ids.map {
                DigestHighlight(linkId: LinkID($0), url: "https://example.com/\($0)")
            }
        )
    }

    @Test func highlightsComeFirstInTheDigestsOrder() {
        let inbox = [Self.link("a"), Self.link("b"), Self.link("c")]
        let today = Today.make(
            digest: Self.digest(["c", "b"]),
            current: inbox,
            inbox: inbox,
            now: Self.now
        )
        #expect(today.picks.map(\.id.rawValue) == ["c", "b", "a"])
    }

    @Test func aHighlightThatIsDoneOrDeletedIsLeftOut() {
        let done = Self.link("done", .done)
        let inbox = [Self.link("a")]
        let today = Today.make(
            digest: Self.digest(["done", "deleted", "a"]),
            current: [done, inbox[0]],
            inbox: inbox,
            now: Self.now
        )
        #expect(today.picks.map(\.id.rawValue) == ["a"])
    }

    @Test func theInboxFillsFreePlacesUnreadAndSummarizedFirst() {
        let inbox = [
            Self.link("seen", .seen),
            Self.link("bare", summary: nil),
            Self.link("new"),
            Self.link("new-older", hoursAgo: 72),
        ]
        let today = Today.make(digest: nil, current: [], inbox: inbox, now: Self.now)
        #expect(today.picks.map(\.id.rawValue) == ["new", "new-older", "bare"])
    }

    @Test func newSinceYesterdayCountsTheLastDay() {
        let inbox = [
            Self.link("a", hoursAgo: 1),
            Self.link("b", .seen, hoursAgo: 23),
            Self.link("c", hoursAgo: 25),
        ]
        let today = Today.make(digest: nil, current: [], inbox: inbox, now: Self.now)
        #expect(today.newSinceYesterday == 2)
        #expect(today.newLine == "2 new since yesterday")
        let marked = today.picks.filter(today.isNewSinceYesterday).map(\.id.rawValue)
        #expect(Set(marked) == ["a", "b"])
    }

    @Test func nothingWaitingIsEmpty() {
        let today = Today.make(digest: nil, current: [], inbox: [], now: Self.now)
        #expect(today.isEmpty)
        #expect(today.newLine == nil)
        #expect(today.minutes == 0)
        #expect(today.subtitle == "")
    }

    @Test func theSubtitleSaysHowManyHowLongAndWhatIsNew() {
        let inbox = [Self.link("a", hoursAgo: 1), Self.link("b", type: .video)]
        let today = Today.make(digest: nil, current: [], inbox: inbox, now: Self.now)
        let minutes = ReadingTime.minutes(.article) + ReadingTime.minutes(.video)
        #expect(today.subtitle == "2 links · about \(minutes) min · 1 new since yesterday")
    }

    @Test func readPicksKeepTheirPlacesForTheDay() {
        let inbox = [Self.link("a"), Self.link("b"), Self.link("c"), Self.link("d")]
        let today = Today.make(digest: nil, current: [], inbox: inbox, now: Self.now, finished: 2)
        #expect(today.picks.count == 1)
        #expect(today.total == Today.pickLimit)
        #expect(today.progressLine == "2 of 3 read")
        #expect(!today.isCaughtUp)
    }

    @Test func theReadCountLastsTheDay() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let today = Today(picks: [], newSinceYesterday: 0, takenAt: Self.now, finished: 2)
        #expect(today.finished(carriedTo: Self.now.addingTimeInterval(60), calendar: calendar) == 2)
        let tomorrow = Self.now.addingTimeInterval(24 * 3600)
        #expect(today.finished(carriedTo: tomorrow, calendar: calendar) == 0)
    }

    @Test func nothingReadIsNotCaughtUp() {
        let today = Today.make(digest: nil, current: [], inbox: [], now: Self.now)
        #expect(!today.isCaughtUp)
        #expect(today.progressLine == nil)
    }

    @Test func minutesAddUpByType() {
        let inbox = [Self.link("a", type: .article), Self.link("b", type: .video)]
        let today = Today.make(digest: nil, current: [], inbox: inbox, now: Self.now)
        #expect(today.minutes == ReadingTime.minutes(.article) + ReadingTime.minutes(.video))
    }

    @Test func aPickWithoutATitleShowsItsSite() {
        var link = Self.link("a")
        link.title = "  "
        link.url = "https://www.example.org/page"
        let pick = TodayPick(link: link)
        #expect(pick.title == "example.org")
        #expect(pick.site == "example.org")
    }

    @Test func theSamplesPickThreeAndSkipTheDoneHighlight() {
        let today = SampleDigestService.today
        #expect(today.picks.map(\.id.rawValue) == ["link-3", "link-2", "link-1"])
        #expect(today.newSinceYesterday == 2)
    }

    @Test func theStoreKeepsAndClearsTheSnapshot() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "today-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = TodayStore(directory: directory)
        #expect(store.load() == nil)

        let today = SampleDigestService.today
        try store.save(today)
        #expect(store.load()?.picks == today.picks)

        store.clear()
        #expect(store.load() == nil)
    }
}
