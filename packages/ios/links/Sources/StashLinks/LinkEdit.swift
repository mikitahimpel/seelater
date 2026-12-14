import StashAPI

/// What an edit of a link's title and tags sends: only the fields that changed, cleaned up the
/// way the api takes them (a tag is lower case, trimmed, at most `maxTagLength` characters).
public struct LinkEdit: Equatable {
    /// The api's longest tag (`TagName` in the contracts).
    public static let maxTagLength = 64
    /// The api's longest title (`LinkTitle` in the contracts).
    public static let maxTitleLength = 1000

    /// The new title, or `nil` to keep the one the link has.
    public let title: LinkTitle?
    /// The new tags, or `nil` to keep them.
    public let tags: [TagName]?

    /// A blank title keeps the link's own: the api has no way to clear one.
    public init(title: String, tags: [String], of link: Link) {
        let trimmed = String(
            title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxTitleLength)
        )
        let newTitle = trimmed.isEmpty || trimmed == link.title ? nil : trimmed
        let cleaned = Self.cleanTags(tags)
        self.title = newTitle
        self.tags = cleaned == link.tags ? nil : cleaned
    }

    public var changesAnything: Bool {
        title != nil || tags != nil
    }

    /// Lower case, trimmed, no empty or repeated ones, in the order given.
    public static func cleanTags(_ tags: [String]) -> [TagName] {
        var seen = Set<String>()
        var cleaned: [TagName] = []
        for tag in tags {
            let name = String(
                tag.trimmingCharacters(in: .whitespacesAndNewlines)
                    .lowercased()
                    .prefix(maxTagLength)
            ).trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty, seen.insert(name).inserted else {
                continue
            }
            cleaned.append(name)
        }
        return cleaned
    }
}
