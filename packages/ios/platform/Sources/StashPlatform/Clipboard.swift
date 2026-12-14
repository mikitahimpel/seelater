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
}
