import Foundation

#if os(iOS)
import SafariServices
import SwiftUI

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

public enum SafariPages {
    public static func canOpen(_ url: URL) -> Bool {
        let scheme = url.scheme?.lowercased()
        return scheme == "http" || scheme == "https"
    }
}
