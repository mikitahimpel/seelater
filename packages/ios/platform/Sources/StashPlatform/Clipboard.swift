import Foundation

#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

/// The system clipboard.
public enum Clipboard {
    /// Puts `url` on the clipboard, as a URL and as its text.
    @MainActor
    public static func copy(_ url: URL) {
        #if os(iOS)
        UIPasteboard.general.url = url
        #elseif os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.absoluteString, forType: .string)
        #endif
    }

    /// The web link the clipboard holds, for an App Intent that was given none. This reads the
    /// clipboard, so iOS may ask once; the app's own screens use `PasteButton` instead.
    @MainActor
    public static func copiedLink() -> URL? {
        #if os(iOS)
        if let url = UIPasteboard.general.url, LinkText.isWeb(url) {
            return url
        }
        return UIPasteboard.general.string.flatMap(LinkText.firstWebURL(in:))
        #else
        return nil
        #endif
    }
}
