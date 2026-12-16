import AuthenticationServices
import Foundation
import SwiftUI

public struct PasskeyAssertion: Sendable, Equatable {
    public let credentialID: Data
    public let clientDataJSON: Data
    public let authenticatorData: Data
    public let signature: Data
    public let userID: Data?

    public init(
        credentialID: Data,
        clientDataJSON: Data,
        authenticatorData: Data,
        signature: Data,
        userID: Data?
    ) {
        self.credentialID = credentialID
        self.clientDataJSON = clientDataJSON
        self.authenticatorData = authenticatorData
        self.signature = signature
        self.userID = userID
    }
}

public enum PasskeyError: Error, Equatable, Sendable {
    case cancelled
    case failed(String)
}

public protocol PasskeyAuthenticating: Sendable {
    @MainActor
    func assertion(relyingPartyID: String, challenge: Data) async throws(PasskeyError)
        -> PasskeyAssertion
}

@MainActor
public struct SystemPasskeyAuthenticator: PasskeyAuthenticating {
    let controller: AuthorizationController

    public init(controller: AuthorizationController) {
        self.controller = controller
    }

    public func assertion(relyingPartyID: String, challenge: Data) async throws(PasskeyError)
        -> PasskeyAssertion
    {
        let provider = ASAuthorizationPlatformPublicKeyCredentialProvider(
            relyingPartyIdentifier: relyingPartyID
        )
        let request = provider.createCredentialAssertionRequest(challenge: challenge)
        request.userVerificationPreference = .required
        let result: ASAuthorizationResult
        do {
            result = try await controller.performRequest(request)
        } catch let error as ASAuthorizationError where error.code == .canceled {
            throw .cancelled
        } catch {
            throw .failed(error.localizedDescription)
        }
        guard case .passkeyAssertion(let assertion) = result else {
            throw .failed("The system did not answer with a passkey.")
        }
        return PasskeyAssertion(
            credentialID: assertion.credentialID,
            clientDataJSON: assertion.rawClientDataJSON,
            authenticatorData: assertion.rawAuthenticatorData,
            signature: assertion.signature,
            userID: assertion.userID
        )
    }
}
