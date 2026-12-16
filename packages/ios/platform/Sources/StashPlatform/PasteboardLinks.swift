import Foundation

#if os(iOS)
import UIKit
#endif

/// What the clipboard holds, learned without reading it: asking whether it has a web link shows
/// no paste alert, and neither does its change count. Reading the link itself goes through
/// SwiftUI's `PasteButton`, which the person taps.
public protocol PasteboardLinkDetecting: Sendable {
    /// Changes whenever something new is copied.
    @MainActor func changeCount() -> Int
    /// Whether the clipboard probably holds a web link.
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

/// A clipboard for tests and previews.
@MainActor
public final class FakePasteboard: PasteboardLinkDetecting {
    private var count: Int
    private var holdsLink: Bool

    public init(holdsLink: Bool = false, changeCount: Int = 1) {
        self.holdsLink = holdsLink
        self.count = changeCount
    }

    /// Something new was copied.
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
