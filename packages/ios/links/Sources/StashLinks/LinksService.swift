import Foundation
import StashAPI

/// What the Inbox, search, a link's screen and the live catch-up ask of the api.
/// `StashLinksService` is the live one; tests, SwiftUI previews and the app's demo launch use
/// `SampleLinksService`.
public protocol LinksService: Sendable {
    /// One page of `feed`, newest first, after `cursor`; only the links in `space` when it is set.
    func feedPage(_ feed: FeedKind, space: SpaceName?, cursor: String?) async throws(LinksFailure)
        -> LinksPage
    /// One page of the links changed since `date` (`updatedAt`), after `cursor`.
    func changedPage(since date: Date, cursor: String?) async throws(LinksFailure) -> LinksPage
    /// The link as stored now (`GET /links/:id`).
    func link(_ id: LinkID) async throws(LinksFailure) -> Link
    func setStatus(_ status: LinkStatusInput, of id: LinkID) async throws(LinksFailure) -> Link
    /// Changes the title and the tags (`PATCH /links/:id`); `nil` leaves a field as it is.
    func edit(_ id: LinkID, title: LinkTitle?, tags: [TagName]?) async throws(LinksFailure) -> Link
    /// The spaces that hold links, the most links first (`GET /spaces`).
    func spaces() async throws(LinksFailure) -> [SpaceSummary]
    func remove(_ id: LinkID) async throws(LinksFailure)
    /// The links that pass `filters`, best first (by meaning when it has words, else newest first).
    func search(_ filters: SearchFilters) async throws(LinksFailure) -> [Link]
}

extension LinksService {
    /// A search by words alone.
    func search(_ text: String) async throws(LinksFailure) -> [Link] {
        try await search(SearchFilters(text: text))
    }
}

/// `LinksService` over the generated client.
public struct StashLinksService: LinksService {
    /// The api's largest page (`maxPageSize` in the links contract).
    public static let maxPageSize = 100
    /// A screen and a half of rows: enough to scroll before the next page is asked for.
    static let feedPageSize = 30
    /// How many pages a search without words reads: 300 links, the newest the person saved.
    static let browsePageLimit = 3

    let client: StashClient

    public init(client: StashClient) {
        self.client = client
    }

    public func feedPage(_ feed: FeedKind, space: SpaceName?, cursor: String?)
        async throws(LinksFailure) -> LinksPage
    {
        do {
            return try await client.links.list(
                status: feed.statusFilter,
                space: space,
                done: feed.doneFilter,
                cursor: cursor,
                limit: Self.feedPageSize,
                sort: .recent
            )
        } catch {
            throw LinksFailure(error)
        }
    }

    public func changedPage(since date: Date, cursor: String?) async throws(LinksFailure)
        -> LinksPage
    {
        do {
            return try await client.links.list(
                updatedSince: date,
                cursor: cursor,
                limit: Self.maxPageSize
            )
        } catch {
            throw LinksFailure(error)
        }
    }

    public func link(_ id: LinkID) async throws(LinksFailure) -> Link {
        do {
            return try await client.links.get(id: id)
        } catch {
            throw LinksFailure(error)
        }
    }

    public func setStatus(_ status: LinkStatusInput, of id: LinkID) async throws(LinksFailure)
        -> Link
    {
        do {
            return try await client.links.update(id: id, LinkPatch(status: status))
        } catch {
            throw LinksFailure(error)
        }
    }

    public func edit(_ id: LinkID, title: LinkTitle?, tags: [TagName]?) async throws(LinksFailure)
        -> Link
    {
        do {
            return try await client.links.update(id: id, LinkPatch(title: title, tags: tags))
        } catch {
            throw LinksFailure(error)
        }
    }

    public func spaces() async throws(LinksFailure) -> [SpaceSummary] {
        do {
            return try await client.links.spaces().spaces
        } catch {
            throw LinksFailure(error)
        }
    }

    public func remove(_ id: LinkID) async throws(LinksFailure) {
        do {
            try await client.links.remove(id: id)
        } catch {
            throw LinksFailure(error)
        }
    }

    public func search(_ filters: SearchFilters) async throws(LinksFailure) -> [Link] {
        if let text = filters.text {
            do {
                return try await searchByMeaning(text, filters)
            } catch {
                throw LinksFailure(error)
            }
        }
        do {
            return try await browse(filters)
        } catch {
            throw LinksFailure(error)
        }
    }

    /// `GET /search` with the filters the api has, then the rest here.
    private func searchByMeaning(_ text: String, _ filters: SearchFilters)
        async throws(SearchError) -> [Link]
    {
        let results = try await client.search(
            q: text,
            status: filters.status,
            tag: filters.tags.first,
            space: filters.space,
            deviceId: filters.deviceID,
            since: filters.since
        )
        return results.hits.map(\.link).filter(filters.accepts)
    }

    /// Without words there is nothing to rank by: pages of `GET /links`, newest first, checked
    /// here, until they pass `since` or `browsePageLimit` pages are read.
    private func browse(_ filters: SearchFilters) async throws(LinksListError) -> [Link] {
        var found: [Link] = []
        var cursor: String?
        for _ in 0..<Self.browsePageLimit {
            let page = try await client.links.list(
                status: filters.status,
                tag: filters.tags.first,
                space: filters.space,
                cursor: cursor,
                limit: Self.maxPageSize,
                sort: .recent
            )
            found += page.items.filter(filters.accepts)
            let oldest = page.items.last?.createdAt
            let passedSince = oldest.map { $0 < (filters.since ?? .distantPast) } ?? true
            guard let next = page.nextCursor, !passedSince else {
                break
            }
            cursor = next
        }
        return found
    }
}
