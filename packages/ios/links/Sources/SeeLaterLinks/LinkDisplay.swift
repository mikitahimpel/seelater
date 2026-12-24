import Foundation
import SeeLaterAPI
import SeeLaterUI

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

    static func githubAvatarURL(_ link: String) -> URL? {
        OwnerAvatar.url(forPage: link)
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
