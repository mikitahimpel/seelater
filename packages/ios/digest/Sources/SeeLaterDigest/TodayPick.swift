import Foundation
import SeeLaterAPI

public struct TodayPick: Codable, Sendable, Hashable, Identifiable {
    public let id: LinkID
    public let url: String
    public let title: String
    public let summary: String?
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

    var isVideo: Bool {
        type == .video
    }

    static func site(_ url: String) -> String {
        guard let host = URL(string: url)?.host() else {
            return url
        }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}
