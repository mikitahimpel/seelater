import Foundation
import StashAPI

/// The links of one feed as loaded so far, newest first, and the cursor of the next page. A feed
/// may keep to one space (`space`), as the Inbox's filter asks.
/// Changes from this iPhone and from the live stream are laid over it in place, the way the web
/// app does: no reload, and rows below a new link slide down instead of jumping.
public struct LinkFeed: Sendable, Equatable {
    public let kind: FeedKind
    /// The space the feed keeps to, or `nil` for every link.
    public let space: SpaceName?
    public private(set) var links: [Link] = []
    public private(set) var nextCursor: String?
    /// Whether a first page has arrived; an empty feed before that is still loading.
    public private(set) var isLoaded = false

    public init(kind: FeedKind, space: SpaceName? = nil) {
        self.kind = kind
        self.space = space
    }

    /// Whether `link` is in `space`: two spaces are one when their names match ignoring case,
    /// as the api compares them. Every link is in no filter (`nil`).
    public static func isIn(_ link: Link, space: SpaceName?) -> Bool {
        guard let space else {
            return true
        }
        guard let name = link.space?.name else {
            return false
        }
        return name.lowercased() == space.lowercased()
    }

    /// Whether `link` belongs in this feed: its status fits and it is in the feed's space.
    public func shows(_ link: Link) -> Bool {
        kind.shows(link.status) && Self.isIn(link, space: space)
    }

    public var hasMore: Bool {
        nextCursor != nil
    }

    /// Starts over with a first page.
    public mutating func replace(with page: LinksPage) {
        links = page.items.filter(shows)
        nextCursor = page.nextCursor
        isLoaded = true
    }

    /// Adds the next page. A link already held (moved up by a change while paging) is skipped.
    public mutating func append(_ page: LinksPage) {
        let held = Set(links.map(\.id))
        let fresh = page.items.filter { !held.contains($0.id) && shows($0) }
        links.append(contentsOf: fresh)
        nextCursor = page.nextCursor
    }

    /// Lays a changed link over the feed: it replaces the row it had, leaves when its status or
    /// space no longer fits, or comes in at its place by the time it was saved. A link older than
    /// every loaded row while more pages wait is left for those pages, so it is not shown twice.
    public mutating func apply(_ link: Link) {
        let index = links.firstIndex { $0.id == link.id }
        let belongs = shows(link)
        switch (index, belongs) {
        case (let index?, true):
            links[index] = link
        case (let index?, false):
            links.remove(at: index)
        case (nil, true):
            insert(link)
        case (nil, false):
            break
        }
    }

    public mutating func remove(_ id: LinkID) {
        links.removeAll { $0.id == id }
    }

    public func link(_ id: LinkID) -> Link? {
        links.first { $0.id == id }
    }

    private mutating func insert(_ link: Link) {
        let position = links.firstIndex { $0.createdAt < link.createdAt }
        guard let position else {
            if !hasMore {
                links.append(link)
            }
            return
        }
        links.insert(link, at: position)
    }
}
