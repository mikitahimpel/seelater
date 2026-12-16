import Foundation
import SeeLaterAPI

public enum TodayLink: Equatable, Sendable {
    public static let scheme = "seelater"
    static let host = "today"
    static let idItem = "id"
    static let urlItem = "url"

    case today
    case open(id: LinkID, url: URL)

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
