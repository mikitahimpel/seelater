import Foundation
import StashAPI

/// How a link reads: a title even when the page has none, the site, its status.
enum LinkDisplay {
    /// The title, or the site while enrichment has not found one.
    static func title(_ link: Link) -> String {
        let title = link.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return title.isEmpty ? host(link.url) : title
    }

    /// The url's host without `www.`, or the whole url when it has none.
    static func host(_ url: String) -> String {
        guard let host = URL(string: url)?.host() else {
            return url
        }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    /// The status as the web app names it: Done is the Inbox's opposite.
    static func status(_ status: LinkStatus) -> String {
        switch status {
        case .new:
            "New"
        case .seen:
            "In Inbox"
        case .done:
            "Done"
        }
    }

    static func url(_ link: Link) -> URL? {
        URL(string: link.url)
    }

    static func imageURL(_ link: Link) -> URL? {
        link.imageUrl.flatMap { URL(string: $0) }
    }

    /// The picture for a small square cover in a row. A GitHub page's preview is a 2:1 card of
    /// text that can't be read at row size, so a repository or profile shows its owner's avatar,
    /// which is square and known at a glance. Every other link keeps its own picture.
    static func thumbnailURL(_ link: Link) -> URL? {
        githubAvatarURL(link.url) ?? imageURL(link)
    }

    /// Side in pixels of the GitHub avatar asked for: a row cover at 3×, and above the 200 px a
    /// picture needs to be a cover (`CoverPictureRules`).
    private static let githubAvatarSide = 256
    /// GitHub paths that are site pages, not an owner.
    private static let githubReservedOwners: Set<String> = [
        "about", "apps", "collections", "explore", "features", "issues", "login", "marketplace",
        "new", "notifications", "orgs", "pricing", "pulls", "search", "settings", "sponsors",
        "topics", "trending",
    ]

    /// `https://github.com/<owner>.png` for a github.com link whose path starts with an owner.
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

    /// The site's own `/favicon.ico`. The api keeps no favicon for a link, and asking the site
    /// itself tells no third party what was saved.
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
