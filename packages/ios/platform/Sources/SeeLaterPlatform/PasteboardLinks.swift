import Foundation

#if os(iOS)
import UIKit
#endif

public protocol PasteboardLinkDetecting: Sendable {
    @MainActor func changeCount() -> Int
    @MainActor func hasLink() async -> Bool
}

#if os(iOS)
public struct SystemPasteboard: PasteboardLinkDetecting {
    public init() {}

    @MainActor public func changeCount() -> Int {
        UIPasteboard.general.changeCount
    }

    @MainActor public func hasLink() async -> Bool {
        let link: PartialKeyPath<UIPasteboard.DetectedValues> = \.probableWebURL
        let found = try? await UIPasteboard.general.detectedPatterns(for: [link])
        return found?.contains(link) ?? false
    }
}
#endif

@MainActor
public final class FakePasteboard: PasteboardLinkDetecting {
    private var count: Int
    private var holdsLink: Bool

    public init(holdsLink: Bool = false, changeCount: Int = 1) {
        self.holdsLink = holdsLink
        self.count = changeCount
    }

    public func copy(holdingLink: Bool) {
        count += 1
        holdsLink = holdingLink
    }

    public func changeCount() -> Int {
        count
    }

    public func hasLink() async -> Bool {
        holdsLink
    }
}
