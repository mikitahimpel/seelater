import Foundation

/// The icons a page names in its `<link rel="…icon…">` tags, best first: Apple touch icons
/// (opaque, drawn for a home screen) before plain ones, larger before smaller. SVG and mask icons
/// are left out: ImageIO cannot draw them.
enum DeclaredIcons {
    /// Link tags sit in the head; a page's first 256 KB holds them even on heavy sites.
    static let readLimit = 262_144

    private static let touchRels: Set<String> = ["apple-touch-icon", "apple-touch-icon-precomposed"]
    private static var linkTag: some RegexComponent {
        #/<link\b[^>]*>/#.ignoresCase()
    }

    private typealias AttributeMatch = (Substring, Substring, Substring?, Substring?, Substring?)

    private static var attribute: Regex<AttributeMatch> {
        #/([a-zA-Z-]+)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))/#
    }

    struct Icon: Equatable {
        let url: URL
        let isTouchIcon: Bool
        let side: Int
    }

    static func urls(in html: Data, page: URL) -> [URL] {
        let text = String(decoding: html.prefix(readLimit), as: UTF8.self)
        return ranked(icons(in: text, page: page)).map(\.url)
    }

    static func icons(in html: String, page: URL) -> [Icon] {
        html.matches(of: linkTag).compactMap { match in
            icon(in: attributes(of: String(html[match.range])), page: page)
        }
    }

    static func ranked(_ icons: [Icon]) -> [Icon] {
        var seen = Set<URL>()
        let sorted = icons.sorted { first, second in
            if first.isTouchIcon != second.isTouchIcon {
                return first.isTouchIcon
            }
            return first.side > second.side
        }
        return sorted.filter { seen.insert($0.url).inserted }
    }

    private static func icon(in attributes: [String: String], page: URL) -> Icon? {
        let relText = (attributes["rel"] ?? "").lowercased()
        let rels = Set(relText.split(separator: " ").map(String.init))
        let isTouchIcon = !rels.isDisjoint(with: touchRels)
        let isPlainIcon = rels.contains("icon")
        guard isTouchIcon || isPlainIcon else {
            return nil
        }
        guard let href = attributes["href"], let url = URL(string: href, relativeTo: page),
              let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http"
        else {
            return nil
        }
        let type = attributes["type"]?.lowercased() ?? ""
        guard !type.contains("svg"), url.pathExtension.lowercased() != "svg" else {
            return nil
        }
        return Icon(
            url: url.absoluteURL, isTouchIcon: isTouchIcon, side: side(attributes["sizes"])
        )
    }

    private static func side(_ sizes: String?) -> Int {
        let declared = (sizes ?? "").lowercased().split(separator: " ").compactMap { size in
            size.split(separator: "x").first.flatMap { Int($0) }
        }
        return declared.max() ?? 0
    }

    private static func attributes(of tag: String) -> [String: String] {
        var found: [String: String] = [:]
        for match in tag.matches(of: attribute) {
            let name = String(match.output.1).lowercased()
            let value = match.output.2 ?? match.output.3 ?? match.output.4 ?? ""
            found[name] = String(value).replacingOccurrences(of: "&amp;", with: "&")
        }
        return found
    }
}
