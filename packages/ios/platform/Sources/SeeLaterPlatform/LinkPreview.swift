import Foundation

public struct LinkPreview: Equatable, Sendable {
    public let url: URL
    public let title: String?
    public let imageURL: URL?
    /// The page says it is a video (`og:type` `video.*`, or an `og:video`), so its picture is a
    /// frame of the video.
    public let isVideo: Bool

    public init(url: URL, title: String? = nil, imageURL: URL? = nil, isVideo: Bool = false) {
        self.url = url
        self.title = title
        self.imageURL = imageURL
        self.isVideo = isVideo
    }

    public var host: String {
        let name = url.host() ?? url.absoluteString
        return name.hasPrefix("www.") ? String(name.dropFirst(4)) : name
    }
}

public protocol LinkPreviewing: Sendable {
    func preview(for url: URL) async -> LinkPreview?
}

public enum LinkPreviewParser {
    public static func parse(html: String, url: URL) -> LinkPreview {
        let metas = metaTags(in: html)
        let title = metas["og:title"] ?? metas["twitter:title"] ?? pageTitle(in: html)
        let image = metas["og:image"] ?? metas["twitter:image"]
        let cleanTitle = title.map(decode)?.trimmingCharacters(in: .whitespacesAndNewlines)
        return LinkPreview(
            url: url,
            title: cleanTitle?.isEmpty == false ? cleanTitle : nil,
            imageURL: image.flatMap { URL(string: decode($0), relativeTo: url)?.absoluteURL },
            isVideo: isVideo(metas)
        )
    }

    private static let videoTags = ["og:video", "og:video:url", "og:video:secure_url"]

    private static func isVideo(_ metas: [String: String]) -> Bool {
        let type = metas["og:type"]?.lowercased() ?? ""
        return type.hasPrefix("video") || videoTags.contains { metas[$0] != nil }
    }

    private static func metaTags(in html: String) -> [String: String] {
        var found: [String: String] = [:]
        for tag in matches(#"<meta\s[^>]*>"#, in: html) {
            let key = (attribute("property", in: tag) ?? attribute("name", in: tag))?.lowercased()
            guard let key, let content = attribute("content", in: tag), found[key] == nil else {
                continue
            }
            found[key] = content
        }
        return found
    }

    private static func pageTitle(in html: String) -> String? {
        matches(#"<title[^>]*>([\s\S]*?)</title>"#, in: html, group: 1).first
    }

    private static func attribute(_ name: String, in tag: String) -> String? {
        let pattern = "\\b\(name)\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)')"
        return matches(pattern, in: tag, group: 1).first ?? matches(pattern, in: tag, group: 2).first
    }

    private static func matches(_ pattern: String, in text: String, group: Int = 0) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
        else {
            return []
        }
        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, range: range).compactMap { match in
            Range(match.range(at: group), in: text).map { String(text[$0]) }
        }
    }

    private static let entities = [
        "&quot;": "\"", "&#39;": "'", "&apos;": "'", "&lt;": "<", "&gt;": ">", "&amp;": "&",
    ]

    private static func decode(_ text: String) -> String {
        entities.reduce(text) { $0.replacingOccurrences(of: $1.key, with: $1.value) }
    }
}

public struct WebLinkPreviewer: LinkPreviewing {
    private static let timeout: TimeInterval = 6
    private static let maxBytes = 262_144

    public init() {}

    public func preview(for url: URL) async -> LinkPreview? {
        var request = URLRequest(url: url)
        request.timeoutInterval = Self.timeout
        request.setValue("bytes=0-\(Self.maxBytes - 1)", forHTTPHeaderField: "Range")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
            let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode)
        else {
            return nil
        }
        let head = data.prefix(Self.maxBytes)
        guard let html = String(data: head, encoding: .utf8)
            ?? String(data: head, encoding: .isoLatin1)
        else {
            return nil
        }
        return LinkPreviewParser.parse(html: html, url: response.url ?? url)
    }
}

public struct SampleLinkPreviewer: LinkPreviewing {
    private let previews: [String: LinkPreview]
    private let delay: Duration

    public init(previews: [LinkPreview] = [], delay: Duration = .zero) {
        self.previews = Dictionary(previews.map { ($0.host, $0) }) { first, _ in first }
        self.delay = delay
    }

    public func preview(for url: URL) async -> LinkPreview? {
        try? await Task.sleep(for: delay)
        return previews[LinkPreview(url: url).host]
    }
}
