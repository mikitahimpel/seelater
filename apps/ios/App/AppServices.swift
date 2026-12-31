import Foundation
import SeeLaterCapture
import SeeLaterPlatform

@MainActor
enum AppServices {
    static let wiring: Result<CaptureWiring, any Error> = Result { try CaptureWiring.make() }
    static let today = TodayWiring.make(isDemo: isDemo)
    static let demoArgument = "-demo"
    static let realSearchModelArgument = "-real-search-model"
    static var isDemo: Bool {
        ProcessInfo.processInfo.arguments.contains(demoArgument)
    }
    static let router = AppRouter()

    static func fixDemoClock() {
        guard isDemo else {
            return
        }
        AppClock.fix(at: AppClock.demoMorning())
    }

    private static var otherUploaders: [String: CaptureUploader] = [:]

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
