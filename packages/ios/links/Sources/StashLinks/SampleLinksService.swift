import Foundation
import StashAPI

/// A `LinksService` that keeps its links in memory: for tests, SwiftUI previews and the app's
/// demo launch (screenshots without an account). Every value in it is invented.
public actor SampleLinksService: LinksService {
    private var links: [Link]
    private let pageSize: Int
    /// What a test wants the next calls to fail with, if anything.
    private var failure: LinksFailure?
    public private(set) var statusChanges: [(LinkID, LinkStatusInput)] = []
    public private(set) var changedSinceAsked: [Date] = []
    public private(set) var edits: [(LinkID, LinkTitle?, [TagName]?)] = []

    /// Links that arrive one per refresh after the first load, as new saves would.
    private var arrivals: [Link]
    private var firstPagesServed = 0

    public init(
        links: [Link] = SampleLinksService.links,
        pageSize: Int = 30,
        arrivals: [Link] = []
    ) {
        self.links = links.sorted { $0.createdAt > $1.createdAt }
        self.pageSize = pageSize
        self.arrivals = arrivals
    }

    public func fail(with failure: LinksFailure?) {
        self.failure = failure
    }

    public func feedPage(_ feed: FeedKind, space: SpaceName?, cursor: String?)
        async throws(LinksFailure) -> LinksPage
    {
        try check()
        if cursor == nil {
            deliverArrival()
        }
        let matching = links.filter { link in
            feed.shows(link.status) && LinkFeed.isIn(link, space: space)
        }
        return page(of: matching, after: cursor)
    }

    public func link(_ id: LinkID) async throws(LinksFailure) -> Link {
        try check()
        guard let link = links.first(where: { $0.id == id }) else {
            throw .notFound
        }
        return link
    }

    public func edit(_ id: LinkID, title: LinkTitle?, tags: [TagName]?) async throws(LinksFailure)
        -> Link
    {
        try check()
        guard let index = links.firstIndex(where: { $0.id == id }) else {
            throw .notFound
        }
        edits.append((id, title, tags))
        if let title {
            links[index].title = title
        }
        if let tags {
            links[index].tags = tags
        }
        links[index].updatedAt = Date()
        return links[index]
    }

    /// The spaces of the links held, the most links first, then by name, as the api orders them.
    public func spaces() async throws(LinksFailure) -> [SpaceSummary] {
        try check()
        var counts: [String: SpaceSummary] = [:]
        // Newest first, so a space keeps the name and colour of its latest link, as on the api.
        for space in links.compactMap(\.space) {
            let key = space.name.lowercased()
            let latest = counts[key].map { Space(name: $0.name, color: $0.color) } ?? space
            let count = (counts[key]?.linkCount ?? 0) + 1
            counts[key] = SpaceSummary(name: latest.name, color: latest.color, linkCount: count)
        }
        return counts.values.sorted { left, right in
            if left.linkCount != right.linkCount {
                return left.linkCount > right.linkCount
            }
            return left.name.localizedStandardCompare(right.name) == .orderedAscending
        }
    }

    public func changedPage(since date: Date, cursor: String?) async throws(LinksFailure)
        -> LinksPage
    {
        try check()
        changedSinceAsked.append(date)
        let matching = links.filter { ($0.updatedAt ?? $0.createdAt) >= date }
        return page(of: matching, after: cursor)
    }

    public func setStatus(_ status: LinkStatusInput, of id: LinkID) async throws(LinksFailure)
        -> Link
    {
        try check()
        guard let index = links.firstIndex(where: { $0.id == id }) else {
            throw .notFound
        }
        statusChanges.append((id, status))
        // The api maps an old client's `archived` to `done`.
        links[index].status = LinkStatus(rawValue: status.rawValue) ?? .done
        links[index].updatedAt = Date()
        return links[index]
    }

    public func remove(_ id: LinkID) async throws(LinksFailure) {
        try check()
        guard links.contains(where: { $0.id == id }) else {
            throw .notFound
        }
        links.removeAll { $0.id == id }
    }

    public func search(_ filters: SearchFilters) async throws(LinksFailure) -> [Link] {
        try check()
        return links.filter { link in
            guard filters.accepts(link) else {
                return false
            }
            guard let text = filters.text else {
                return true
            }
            let fields = [link.title, link.summary, link.url].compactMap { $0 } + link.tags
            let haystack = fields.joined(separator: " ")
            return haystack.localizedStandardContains(text)
        }
    }

    /// From the second first page on, one waiting arrival joins the links, saved just now.
    private func deliverArrival() {
        firstPagesServed += 1
        guard firstPagesServed > 1, !arrivals.isEmpty else {
            return
        }
        var arrival = arrivals.removeFirst()
        arrival.createdAt = Date()
        arrival.updatedAt = arrival.createdAt
        links.insert(arrival, at: 0)
    }

    private func check() throws(LinksFailure) {
        if let failure {
            throw failure
        }
    }

    /// A page of `matching` after `cursor`, where a cursor is the index of the page's first link.
    private func page(of matching: [Link], after cursor: String?) -> LinksPage {
        let start = cursor.flatMap(Int.init) ?? 0
        let end = min(start + pageSize, matching.count)
        let items = start < end ? Array(matching[start..<end]) : []
        let next = end < matching.count ? String(end) : nil
        return LinksPage(items: items, nextCursor: next)
    }
}

extension SampleLinksService {
    /// The links' times count back from the first use, so a screenshot reads "12 min ago" on any
    /// day.
    public static let now = Date()

    /// Invented links of every type and status.
    public static let links: [Link] = [
        sample(
            1, "https://example.com/essays/slow-software",
            "In praise of slow software",
            "Why tools that take a moment to think often age better than the ones that rush.",
            .article, .new, minutesAgo: 12, tags: ["software", "essays"], picture: "slow-software",
            space: reading, from: SampleDevicesService.laptopID
        ),
        sample(
            2, "https://video.example.org/watch/garden-cities",
            "Garden cities, a hundred years on",
            "A walk through three planned towns and what their streets got right.",
            .video, .new, minutesAgo: 95, tags: ["cities"], picture: "garden-cities",
            space: reading, from: SampleDevicesService.phoneID
        ),
        sample(
            3, "https://github.com/example-owner/tidy-tabs",
            "tidy-tabs: close what you finished",
            "A small command-line tool that groups open tabs by site and age.",
            .repo, .seen, minutesAgo: 60 * 5, tags: ["tools"],
            space: work, from: SampleDevicesService.laptopID
        ),
        sample(
            4, "https://example.com/notes/sourdough-schedule",
            "A sourdough schedule for people with jobs",
            "Feed at night, shape in the morning, bake after work.",
            .article, .seen, minutesAgo: 60 * 26, tags: ["cooking"], picture: "sourdough",
            space: home, from: SampleDevicesService.homeID
        ),
        sample(
            5, "https://app.example.org/",
            "Plain Calendar",
            "A calendar that shows the week as text.",
            .tool, .new, minutesAgo: 60 * 50, tags: [], picture: "notebook",
            space: work, from: SampleDevicesService.laptopID
        ),
        sample(
            6, "https://example.net/longreads/lighthouse-keepers",
            "The last lighthouse keepers",
            "Letters from the people who kept the lights on before automation.",
            .article, .done, minutesAgo: 60 * 24 * 4, tags: ["history"], picture: "lighthouse"
        ),
    ]

    static let reading = Space(name: "Reading", color: .blue)
    static let work = Space(name: "Work", color: .green)
    static let home = Space(name: "Home", color: .orange)

    static func sample(
        _ number: Int,
        _ url: String,
        _ title: String,
        _ summary: String,
        _ type: LinkType,
        _ status: LinkStatus,
        minutesAgo: Int,
        tags: [String],
        picture: String? = nil,
        space: Space? = nil,
        from device: DeviceID? = nil
    ) -> Link {
        let created = now.addingTimeInterval(-Double(minutesAgo) * 60)
        return Link(
            id: LinkID("link-\(number)"),
            url: url,
            title: title,
            status: status,
            type: type,
            summary: summary,
            imageUrl: picture.flatMap(DemoPictures.url),
            tags: tags,
            sourceDeviceId: device,
            createdAt: created,
            updatedAt: created,
            space: space
        )
    }
}
