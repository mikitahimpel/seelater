import Foundation

public enum LinkText {
    public static func firstWebURL(in text: String) -> URL? {
        let types = NSTextCheckingResult.CheckingType.link.rawValue
        guard let detector = try? NSDataDetector(types: types) else {
            return nil
        }
        let range = NSRange(text.startIndex..., in: text)
        let matches = detector.matches(in: text, options: [], range: range)
        return matches.lazy.compactMap(\.url).first(where: isWeb)
    }

    public static func webURL(typed text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return nil
        }
        if let url = firstWebURL(in: trimmed) {
            return url
        }
        guard !trimmed.contains(where: \.isWhitespace), !trimmed.contains("://") else {
            return nil
        }
        guard let url = URL(string: "https://\(trimmed)"), isBareAddress(url) else {
            return nil
        }
        return url
    }

    public static func isWeb(_ url: URL) -> Bool {
        url.scheme == "https" || url.scheme == "http"
    }

    private static func isBareAddress(_ url: URL) -> Bool {
        guard let host = url.host(), host.contains("."),
            let ending = host.split(separator: ".").last
        else {
            return false
        }
        return ending.count >= 2 && ending.allSatisfy(\.isLetter)
    }
}
