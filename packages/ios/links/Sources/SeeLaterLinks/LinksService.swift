import Foundation
import SeeLaterAPI

public protocol LinksService: Sendable {
    func feedPage(_ feed: FeedKind, space: SpaceName?, cursor: String?) async throws(LinksFailure)
        -> LinksPage
    func changedPage(since date: Date, cursor: String?) async throws(LinksFailure) -> LinksPage
    func link(_ id: LinkID) async throws(LinksFailure) -> Link
    func setStatus(_ status: LinkStatusInput, of id: LinkID) async throws(LinksFailure) -> Link
    func edit(_ id: LinkID, title: LinkTitle?, tags: [TagName]?) async throws(LinksFailure) -> Link
    func spaces() async throws(LinksFailure) -> [SpaceSummary]
    func remove(_ id: LinkID) async throws(LinksFailure)
    func search(_ filters: SearchFilters) async throws(LinksFailure) -> [Link]
}

extension LinksService {
    func search(_ text: String) async throws(LinksFailure) -> [Link] {
        try await search(SearchFilters(text: text))
    }
}

public struct SeeLaterLinksService: LinksService {
    public static let maxPageSize = 100
    static let feedPageSize = 30
    static let browsePageLimit = 3

    let client: SeeLaterClient

    public init(client: SeeLaterClient) {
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
