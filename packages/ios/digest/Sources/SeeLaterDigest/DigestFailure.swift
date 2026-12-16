import SeeLaterAPI

public enum DigestFailure: Error, Sendable, Equatable {
    case unauthorized
    case notFound
    case unreachable
    case unexpected(String)

    public var message: String {
        switch self {
        case .unauthorized:
            "This iPhone is signed out."
        case .notFound:
            "This link was deleted."
        case .unreachable:
            "SeeLater can't be reached. Check the connection and try again."
        case .unexpected:
            "Something went wrong. Try again."
        }
    }

    init(_ failure: SeeLaterFailure) {
        switch failure {
        case .transport:
            self = .unreachable
        default:
            self = .unexpected(String(describing: failure))
        }
    }

    init(_ error: LinksListError) {
        switch error {
        case .unauthorized:
            self = .unauthorized
        case .unexpected(let failure):
            self.init(failure)
        }
    }

    init(_ error: LinksUpdateError) {
        switch error {
        case .unauthorized:
            self = .unauthorized
        case .notFound:
            self = .notFound
        case .unexpected(let failure):
            self.init(failure)
        }
    }
}
