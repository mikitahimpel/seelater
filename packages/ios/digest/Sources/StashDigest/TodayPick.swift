import Foundation
import StashAPI

/// One link picked for today, with what a row, the widget and the reminder show of it. Codable,
/// because the snapshot in the App Group carries it to the widget.
public struct TodayPick: Codable, Sendable, Hashable, Identifiable {
    public let id: LinkID
    public let url: String
    public let title: String
    public let summary: String?
    /// The site, `example.com`.
    public let site: String
    public let type: LinkType?
    public let isNew: Bool
    public let imageURL: String?
    public let savedAt: Date

    public init(
        id: LinkID,
        url: String,
        title: String,
        summary: String?,
        site: String,
        type: LinkType?,
        isNew: Bool,
        imageURL: String?,
        savedAt: Date
    ) {
        self.id = id
        self.url = url
        self.title = title
        self.summary = summary
        self.site = site
        self.type = type
        self.isNew = isNew
        self.imageURL = imageURL
        self.savedAt = savedAt
    }

    /// A pick from the link as it is now. The digest's summary stands in while the link has none.
    public init(link: Link, digestSummary: String? = nil) {
        let site = Self.site(link.url)
        let title = link.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let summary = link.summary ?? digestSummary
        self.init(
            id: link.id,
            url: link.url,
            title: title.isEmpty ? site : title,
            summary: summary?.isEmpty == true ? nil : summary,
            site: site,
            type: link.type,
            isNew: link.status == .new,
            imageURL: link.imageUrl,
            savedAt: link.createdAt
        )
    }

    /// The pick as a link, for a link's screen to show at once while it loads the link as stored.
    public var link: Link {
        Link(
            id: id,
            url: url,
            title: title,
            status: isNew ? .new : .seen,
            type: type,
            summary: summary,
            imageUrl: imageURL,
            tags: [],
            createdAt: savedAt
        )
    }

    public var minutes: Int {
        ReadingTime.minutes(type)
    }

    /// The url's host without `www.`, or the whole url when it has none.
    static func site(_ url: String) -> String {
        guard let host = URL(string: url)?.host() else {
            return url
        }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}
