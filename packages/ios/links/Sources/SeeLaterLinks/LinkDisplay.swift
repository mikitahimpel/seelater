import Foundation
import SeeLaterAPI

enum LinkDisplay {
    static func title(_ link: Link) -> String {
        let title = link.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return title.isEmpty ? host(link.url) : title
    }

    static func host(_ url: String) -> String {
        guard let host = URL(string: url)?.host() else {
            return url
        }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    static func status(_ status: LinkStatus) -> String {
        switch status {
        case .new:
            "New"
        case .seen:
            "In Inbox"
        case .done:
            "Done"
        case .unknown:
            "In Inbox"
        }
    }

    static func url(_ link: Link) -> URL? {
        URL(string: link.url)
    }

    static func imageURL(_ link: Link) -> URL? {
        link.imageUrl.flatMap { URL(string: $0) }
    }

    static func thumbnailURL(_ link: Link) -> URL? {
        githubAvatarURL(link.url) ?? imageURL(link)
    }

    private static let githubAvatarSide = 256
    private static let githubReservedOwners: Set<String> = [
        "about", "apps", "collections", "explore", "features", "issues", "login", "marketplace",
        "new", "notifications", "orgs", "pricing", "pulls", "search", "settings", "sponsors",
        "topics", "trending",
    ]

    static func githubAvatarURL(_ link: String) -> URL? {
        guard let url = URL(string: link), host(link) == "github.com" else {
            return nil
        }
        let parts = url.path().split(separator: "/")
        guard let owner = parts.first.map(String.init),
            !githubReservedOwners.contains(owner.lowercased())
        else {
            return nil
        }
        return URL(string: "https://github.com/\(owner).png?size=\(githubAvatarSide)")
    }

    static func faviconURL(_ link: Link) -> URL? {
        guard let url = URL(string: link.url),
              let scheme = url.scheme,
              let host = url.host()
        else {
            return nil
        }
        return URL(string: "\(scheme)://\(host)/favicon.ico")
    }
}
