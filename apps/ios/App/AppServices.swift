import Foundation
import StashCapture

/// The app process's services, made once: a background session identifier may have only one
/// `URLSession` per process, and the App Intent runs in this process too.
@MainActor
enum AppServices {
    static let wiring: Result<CaptureWiring, any Error> = Result { try CaptureWiring.make() }
    /// Today's snapshot, the widget and the evening reminder; the background refresh uses it too.
    static let today = TodayWiring.make(isDemo: isDemo)
    /// The launch argument that starts the app on invented links and tabs, signed in and with no
    /// server: for simulator screenshots and the UI tests (`-demo`).
    static let demoArgument = "-demo"
    /// With `-demo`, search plain words with the on-device model instead of the scripted reading
    /// the UI tests rely on (`-real-search-model`).
    static let realSearchModelArgument = "-real-search-model"
    static var isDemo: Bool {
        ProcessInfo.processInfo.arguments.contains(demoArgument)
    }
    /// The tab on screen; the notification's tap and the widget's links switch it.
    static let router = AppRouter()

    private static var otherUploaders: [String: CaptureUploader] = [:]

    /// The uploader that owns the background session `identifier`, made on first use.
    static func uploader(for identifier: String) -> CaptureUploader? {
        guard case .success(let wiring) = wiring else {
            return nil
        }
        if identifier == wiring.uploader.sessionIdentifier {
            return wiring.uploader
        }
        if let existing = otherUploaders[identifier] {
            return existing
        }
        let uploader = wiring.uploader(sessionIdentifier: identifier)
        otherUploaders[identifier] = uploader
        return uploader
    }
}
