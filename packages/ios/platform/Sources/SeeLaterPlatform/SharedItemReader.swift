#if os(iOS)
import Foundation
import UIKit
import UniformTypeIdentifiers

public struct SharedLink: Sendable, Equatable {
    public let url: URL
    public let title: String?

    public init(url: URL, title: String?) {
        self.url = url
        self.title = title
    }
}

public enum SharedItemReader {
    @MainActor
    public static func firstLink(in items: [NSExtensionItem]) async -> SharedLink? {
        for item in items {
            let title = title(of: item)
            for provider in item.attachments ?? [] {
                if let url = await webURL(from: provider) {
                    return SharedLink(url: url, title: title == url.absoluteString ? nil : title)
                }
            }
            if let url = title.flatMap(LinkText.firstWebURL(in:)) {
                return SharedLink(url: url, title: nil)
            }
        }
        return nil
    }

    private static func title(of item: NSExtensionItem) -> String? {
        let text = item.attributedTitle?.string ?? item.attributedContentText?.string
        let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    @MainActor
    private static func webURL(from provider: NSItemProvider) async -> URL? {
        if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
            let url = await loadURL(provider)
            if let url, isWeb(url) {
                return url
            }
        }
        if provider.hasItemConformingToTypeIdentifier(UTType.text.identifier) {
            let text = await loadText(provider)
            return text.flatMap(LinkText.firstWebURL(in:))
        }
        return nil
    }

    @MainActor
    private static func loadURL(_ provider: NSItemProvider) async -> URL? {
        await withCheckedContinuation { continuation in
            _ = provider.loadObject(ofClass: URL.self) { @Sendable url, _ in
                continuation.resume(returning: url)
            }
        }
    }

    @MainActor
    private static func loadText(_ provider: NSItemProvider) async -> String? {
        await withCheckedContinuation { continuation in
            _ = provider.loadObject(ofClass: String.self) { @Sendable text, _ in
                continuation.resume(returning: text)
            }
        }
    }

    static func isWeb(_ url: URL) -> Bool {
        LinkText.isWeb(url)
    }
}
#endif
