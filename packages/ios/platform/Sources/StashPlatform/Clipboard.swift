import Foundation

#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

public enum Clipboard {
    @MainActor
    public static func copy(_ url: URL) {
        #if os(iOS)
        UIPasteboard.general.url = url
        #elseif os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.absoluteString, forType: .string)
        #endif
    }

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
