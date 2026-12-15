import Foundation
import StashAPI

/// A `DigestService` that keeps a digest and its links in memory: for tests, SwiftUI previews and
/// the app's demo launch. Every value in it is invented.
public actor SampleDigestService: DigestService {
    private var digest: Digest?
    private var links: [Link]
    /// What a test wants the next calls to fail with, if anything.
    private var failure: DigestFailure?
    public private(set) var statusChanges: [(LinkID, LinkStatusInput)] = []

    public init(
        digest: Digest? = SampleDigestService.digest,
        links: [Link] = SampleDigestService.links
    ) {
        self.digest = digest
        self.links = links.sorted { $0.createdAt > $1.createdAt }
    }

    /// No digest and no links: a new account.
    public static func empty() -> SampleDigestService {
        SampleDigestService(digest: nil, links: [])
    }

    public func fail(with failure: DigestFailure?) {
        self.failure = failure
    }

    public func latestDigest() async throws(DigestFailure) -> Digest? {
        try check()
        return digest
    }

    public func links(_ ids: [LinkID]) async throws(DigestFailure) -> [Link] {
        try check()
        return links.filter { ids.contains($0.id) }
    }

    public func inbox(limit: Int) async throws(DigestFailure) -> [Link] {
        try check()
        return Array(links.filter { $0.status != .done }.prefix(limit))
    }

    public func setStatus(_ status: LinkStatusInput, of id: LinkID) async throws(DigestFailure)
        -> Link
    {
        try check()
        guard let index = links.firstIndex(where: { $0.id == id }) else {
            throw .notFound
        }
        statusChanges.append((id, status))
        links[index].status = LinkStatus(rawValue: status.rawValue) ?? .done
        links[index].updatedAt = Date()
        return links[index]
    }

    private func check() throws(DigestFailure) {
        if let failure {
            throw failure
        }
    }
}

extension SampleDigestService {
    /// The samples' times count back from the first use, so "new since yesterday" holds on any
    /// day.
    public static let now = Date()

    /// Invented links: two of the last day, the rest older, one done.
    public static let links: [Link] = [
        sample(
            1, "https://example.com/essays/slow-software", "In praise of slow software",
            "Why tools that take a moment to think often age better than the ones that rush.",
            .article, .new, hoursAgo: 3
        ),
        sample(
            2, "https://video.example.org/watch/garden-cities", "Garden cities, a hundred years on",
            "A walk through three planned towns and what their streets got right.",
            .video, .new, hoursAgo: 20
        ),
        sample(
            3, "https://example.net/longreads/night-trains", "The quiet return of night trains",
            "Sleeper routes are coming back across Europe. What it takes to run one.",
            .article, .new, hoursAgo: 60
        ),
        sample(
            4, "https://github.com/example-owner/tidy-tabs", "tidy-tabs: close what you finished",
            "A small command-line tool that groups open tabs by site and age.",
            .repo, .seen, hoursAgo: 80
        ),
        sample(
            5, "https://example.com/notes/sourdough-schedule",
            "A sourdough schedule for people with jobs",
            "Feed at night, shape in the morning, bake after work.",
            .article, .done, hoursAgo: 100
        ),
    ]

    /// The week's digest: two highlights still waiting and one already done.
    public static let digest = digest(highlighting: [links[2], links[4], links[1]])

    /// A week's digest that highlights `links`, in that order: for a demo that shares its links
    /// with another sample service.
    public static func digest(highlighting links: [Link]) -> Digest {
        Digest(
            periodStart: now.addingTimeInterval(-7 * 24 * 3600),
            periodEnd: now.addingTimeInterval(-3600),
            generatedAt: now.addingTimeInterval(-3600),
            totals: DigestTotals(saved: links.count, seen: 0, done: 0),
            topTags: [],
            topTypes: [],
            highlights: links.map(highlight)
        )
    }

    /// Today from the samples, as a fresh load would put it together.
    public static let today = Today.make(
        digest: digest,
        current: links,
        inbox: links.filter { $0.status != .done },
        now: now
    )

    static func highlight(_ link: Link) -> DigestHighlight {
        DigestHighlight(linkId: link.id, url: link.url, title: link.title, summary: link.summary)
    }

    static func sample(
        _ number: Int,
        _ url: String,
        _ title: String,
        _ summary: String,
        _ type: LinkType,
        _ status: LinkStatus,
        hoursAgo: Double
    ) -> Link {
        let created = now.addingTimeInterval(-hoursAgo * 3600)
        return Link(
            id: LinkID("link-\(number)"),
            url: url,
            title: title,
            status: status,
            type: type,
            summary: summary,
            tags: [],
            createdAt: created,
            updatedAt: created
        )
    }
}
