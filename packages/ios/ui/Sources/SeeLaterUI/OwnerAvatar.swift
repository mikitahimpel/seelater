import Foundation

public enum OwnerAvatar {
    static let side = 256
    private static let reservedOwners: Set<String> = [
        "about", "apps", "collections", "explore", "features", "issues", "login", "marketplace",
        "new", "notifications", "orgs", "pricing", "pulls", "search", "settings", "sponsors",
        "topics", "trending",
    ]

    public static func url(forPage page: String) -> URL? {
        guard let url = URL(string: page), let host = url.host()?.lowercased(),
            host == "github.com" || host == "www.github.com"
        else {
            return nil
        }
        guard let owner = url.path().split(separator: "/").first.map(String.init),
            !reservedOwners.contains(owner.lowercased())
        else {
            return nil
        }
        return URL(string: "https://github.com/\(owner).png?size=\(side)")
    }
}
