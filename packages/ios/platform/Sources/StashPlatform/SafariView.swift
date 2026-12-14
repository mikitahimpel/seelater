import Foundation

#if os(iOS)
import SafariServices
import SwiftUI

/// A web page in Safari's in-app browser (`SFSafariViewController`): the person stays in the app
/// with Safari's reader, sign-ins and share sheet. Present it full screen; its Done button calls
/// `onDone`. It only takes `http` and `https` pages (`canOpen`).
public struct SafariView: UIViewControllerRepresentable {
    let url: URL
    let onDone: @MainActor () -> Void

    public init(url: URL, onDone: @escaping @MainActor () -> Void) {
        self.url = url
        self.onDone = onDone
    }

    public func makeUIViewController(context: Context) -> SFSafariViewController {
        let controller = SFSafariViewController(url: url)
        controller.dismissButtonStyle = .done
        controller.delegate = context.coordinator
        return controller
    }

    public func updateUIViewController(_ controller: SFSafariViewController, context: Context) {
        context.coordinator.onDone = onDone
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(onDone: onDone)
    }

    @MainActor
    public final class Coordinator: NSObject, @MainActor SFSafariViewControllerDelegate {
        var onDone: @MainActor () -> Void

        init(onDone: @escaping @MainActor () -> Void) {
            self.onDone = onDone
        }

        public func safariViewControllerDidFinish(_ controller: SFSafariViewController) {
            onDone()
        }
    }
}
#endif

/// Which pages the in-app browser can show.
public enum SafariPages {
    /// `SFSafariViewController` raises an exception on anything but a web page.
    public static func canOpen(_ url: URL) -> Bool {
        let scheme = url.scheme?.lowercased()
        return scheme == "http" || scheme == "https"
    }
}
