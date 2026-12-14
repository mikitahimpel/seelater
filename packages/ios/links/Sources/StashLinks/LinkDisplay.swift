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
