import Foundation
import StashAPI

/// Where a tap on the widget leads, as a URL of the app's own scheme: Today, or one of its links,
/// which the app opens in the browser (and marks seen) after switching to Today.
public enum TodayLink: Equatable, Sendable {
    /// The scheme the app registers (`CFBundleURLTypes` in `apps/ios/project.yml`).
    public static let scheme = "seelater"
    static let host = "today"
    static let idItem = "id"
    static let urlItem = "url"

    case today
    case open(id: LinkID, url: URL)

    /// `seelater://today`, or `seelater://today?id=<id>&url=<url>`.
    public var url: URL {
        var components = URLComponents()
        components.scheme = Self.scheme
        components.host = Self.host
        if case .open(let id, let url) = self {
            components.queryItems = [
                URLQueryItem(name: Self.idItem, value: id.rawValue),
                URLQueryItem(name: Self.urlItem, value: url.absoluteString),
            ]
        }
        return components.url!
    }

    /// The link a URL stands for, or `nil` when it is not one of the app's. A link to a page
    /// that is not http(s) falls back to Today: the widget only ever writes web pages.
    public init?(url: URL) {
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        guard let components, components.scheme == Self.scheme, components.host == Self.host
        else {
            return nil
        }
        let items = components.queryItems ?? []
        let id = items.first { $0.name == Self.idItem }?.value
        let page = items.first { $0.name == Self.urlItem }?.value.flatMap(URL.init(string:))
        guard let id, let page, ["http", "https"].contains(page.scheme) else {
            self = .today
            return
        }
        self = .open(id: LinkID(id), url: page)
    }
}
