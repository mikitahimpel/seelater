import Foundation

public enum CaptureError: Error, Equatable, Sendable, LocalizedError {
    case notAWebLink
    case storage(String)

    public var errorDescription: String? {
        switch self {
        case .notAWebLink:
            "Only web links can be saved to SeeLater."
        case .storage:
            "This iPhone couldn't keep the link. Try again."
        }
    }
}
