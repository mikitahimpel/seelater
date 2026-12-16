import SeeLaterAPI

public struct LinkEdit: Equatable {
    public static let maxTagLength = 64
    public static let maxTitleLength = 1000

    public let title: LinkTitle?
    public let tags: [TagName]?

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
