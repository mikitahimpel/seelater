import Foundation
import SeeLaterAPI

public struct LinkFeed: Sendable, Equatable {
    public let kind: FeedKind
    public let space: SpaceName?
    public private(set) var links: [Link] = []
    public private(set) var nextCursor: String?
    public private(set) var isLoaded = false

    public init(kind: FeedKind, space: SpaceName? = nil) {
        self.kind = kind
        self.space = space
    }

    public static func isIn(_ link: Link, space: SpaceName?) -> Bool {
        guard let space else {
            return true
        }
        guard let name = link.space?.name else {
            return false
        }
        return name.lowercased() == space.lowercased()
    }

    public func shows(_ link: Link) -> Bool {
        kind.shows(link.status) && Self.isIn(link, space: space)
    }

    public var hasMore: Bool {
        nextCursor != nil
    }

    public mutating func replace(with page: LinksPage) {
        links = page.items.filter(shows)
        nextCursor = page.nextCursor
        isLoaded = true
    }

    public mutating func append(_ page: LinksPage) {
        let held = Set(links.map(\.id))
        let fresh = page.items.filter { !held.contains($0.id) && shows($0) }
        links.append(contentsOf: fresh)
        nextCursor = page.nextCursor
    }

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
