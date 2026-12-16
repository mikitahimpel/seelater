import Foundation

public enum SignInError: Error, Equatable, Sendable {
    case cancelled
    case notAllowed
    case googleNotAllowed
    case expired
    case rateLimited
    case offline
    case keychain
    case unexpected(String)

    public var message: String {
        switch self {
        case .cancelled:
            "Sign-in was cancelled."
        case .notAllowed:
            "This passkey can't sign in to SeeLater. Use the passkey you made on the web."
        case .googleNotAllowed:
            "This Google account isn't on SeeLater yet. Open the invite link you got, "
                + "or sign in with your passkey."
        case .expired:
            "Signing in took too long. Try again."
        case .rateLimited:
            "Too many tries. Wait a minute and try again."
        case .offline:
            "SeeLater can't be reached. Check the connection and try again."
        case .keychain:
            "Signed in, but this iPhone couldn't keep the key. Try again."
        case .unexpected(let detail):
            "Something went wrong: \(detail)"
        }
    }
}
