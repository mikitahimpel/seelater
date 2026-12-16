import Foundation
import SeeLaterAPI
import SeeLaterPlatform

enum PasskeyJSON {
    struct RequestOptions: Equatable {
        let challenge: Data
        let relyingPartyID: String?
    }

    static func requestOptions(from options: JSONValue) -> RequestOptions? {
        guard case .object(let fields) = options,
            case .string(let challengeText)? = fields["challenge"],
            let challenge = Base64URL.decode(challengeText)
        else {
            return nil
        }
        var relyingPartyID: String?
        if case .string(let id)? = fields["rpId"] {
            relyingPartyID = id
        }
        return RequestOptions(challenge: challenge, relyingPartyID: relyingPartyID)
    }

    static func credential(from assertion: PasskeyAssertion) -> PasskeyCredential {
        let id = Base64URL.encode(assertion.credentialID)
        var response: [String: JSONValue] = [
            "clientDataJSON": .string(Base64URL.encode(assertion.clientDataJSON)),
            "authenticatorData": .string(Base64URL.encode(assertion.authenticatorData)),
            "signature": .string(Base64URL.encode(assertion.signature)),
        ]
        if let userID = assertion.userID {
            response["userHandle"] = .string(Base64URL.encode(userID))
        }
        return PasskeyCredential(
            id: id,
            rawId: id,
            type: .publicKey,
            response: .object(response),
            clientExtensionResults: .object([:]),
            authenticatorAttachment: "platform"
        )
    }
}
