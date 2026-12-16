import SeeLaterAPI

public enum LinksFailure: Error, Sendable, Equatable {
    case unauthorized
    case notFound
    case unreachable
    case refused(String)
    case unexpected(String)

    public var message: String {
        switch self {
        case .unauthorized:
            "This iPhone is signed out."
        case .notFound:
            "This link was deleted."
        case .unreachable:
            "SeeLater can't be reached. Check the connection and try again."
        case .refused(let message):
            message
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

    init(_ error: LinksGetError) {
        switch error {
        case .unauthorized:
            self = .unauthorized
        case .notFound:
            self = .notFound
        case .unexpected(let failure):
            self.init(failure)
        }
    }

    init(_ error: LinksSpacesError) {
        switch error {
        case .unauthorized:
            self = .unauthorized
        case .unexpected(let failure):
            self.init(failure)
        }
    }

    init(_ error: DevicesListError) {
        switch error {
        case .unauthorized:
            self = .unauthorized
        case .unexpected(let failure):
            self.init(failure)
        }
    }

    init(_ error: DevicesSendCommandError) {
        switch error {
        case .unauthorized:
            self = .unauthorized
        case .notFound:
            self = .notFound
        case .conflict(let conflict):
            self = .refused(conflict.message)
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

    init(_ error: LinksRemoveError) {
        switch error {
        case .unauthorized:
            self = .unauthorized
        case .notFound:
            self = .notFound
        case .unexpected(let failure):
            self.init(failure)
        }
    }

    init(_ error: SearchError) {
        switch error {
        case .unauthorized:
            self = .unauthorized
        case .unexpected(let failure):
            self.init(failure)
        }
    }
}
