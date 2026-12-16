import Foundation
import SeeLaterAPI
import SeeLaterPlatform

public struct SignInFlow: Sendable {
    let apiBaseURL: URL
    let relyingPartyID: String
    let credentials: CredentialStore
    let makeSession: @Sendable () -> URLSession

    public init(
        apiBaseURL: URL,
        relyingPartyID: String,
        credentials: CredentialStore,
        makeSession: @escaping @Sendable () -> URLSession = {
            URLSession(configuration: .ephemeral)
        }
    ) {
        self.apiBaseURL = apiBaseURL
        self.relyingPartyID = relyingPartyID
        self.credentials = credentials
        self.makeSession = makeSession
    }

    @MainActor
    public func signIn(
        deviceName: String,
        using authenticator: some PasskeyAuthenticating
    ) async throws(SignInError) -> DeviceCredentials {
        let session = makeSession()
        defer { session.finishTasksAndInvalidate() }
        let client = SeeLaterClient(baseURL: apiBaseURL, session: session, token: { nil })
        let challenge = try await Self.requestChallenge(client)
        guard let options = PasskeyJSON.requestOptions(from: challenge.options) else {
            throw .unexpected("The sign-in options were not understood.")
        }
        let assertion = try await Self.assert(
            with: authenticator,
            relyingPartyID: options.relyingPartyID ?? relyingPartyID,
            challenge: options.challenge
        )
        try await Self.startSession(
            client,
            challengeID: challenge.challengeId,
            assertion: assertion
        )
        let created = try await Self.registerDevice(client, name: deviceName)
        await Self.endSession(client)
        do {
            try credentials.save(created)
        } catch {
            throw .keychain
        }
        return created
    }

    static func requestChallenge(_ client: SeeLaterClient) async throws(SignInError)
        -> PasskeyChallenge
    {
        do {
            return try await client.signIn.passkeyOptions()
        } catch {
            switch error {
            case .rateLimited:
                throw .rateLimited
            case .unexpected(let failure):
                throw SignInError(failure)
            }
        }
    }

    @MainActor
    static func assert(
        with authenticator: some PasskeyAuthenticating,
        relyingPartyID: String,
        challenge: Data
    ) async throws(SignInError) -> PasskeyAssertion {
        do {
            return try await authenticator.assertion(
                relyingPartyID: relyingPartyID,
                challenge: challenge
            )
        } catch {
            switch error {
            case .cancelled:
                throw .cancelled
            case .failed(let detail):
                throw .unexpected(detail)
            }
        }
    }

    static func startSession(
        _ client: SeeLaterClient,
        challengeID: ChallengeID,
        assertion: PasskeyAssertion
    ) async throws(SignInError) {
        let body = PasskeySignIn(
            challengeId: challengeID,
            credential: PasskeyJSON.credential(from: assertion)
        )
        do {
            _ = try await client.signIn.passkeySignIn(body)
        } catch {
            switch error {
            case .loginNotAllowed:
                throw .notAllowed
            case .rateLimited:
                throw .rateLimited
            case .unexpected(let failure):
                throw SignInError(failure)
            }
        }
    }

    static func registerDevice(_ client: SeeLaterClient, name: String) async throws(SignInError)
        -> DeviceCredentials
    {
        let device: Device
        do {
            device = try await client.devices.register(RegisterDevice(name: name, kind: .ios))
        } catch {
            throw SignInError(endpointError: error)
        }
        do {
            let token = try await client.tokens.create(CreateToken(deviceId: device.id))
            return DeviceCredentials(deviceID: device.id, tokenID: token.id, token: token.token)
        } catch {
            try? await client.devices.remove(id: device.id)
            throw SignInError(endpointError: error)
        }
    }

    static func endSession(_ client: SeeLaterClient) async {
        try? await client.auth.logout()
    }
}

extension SignInError {
    init(_ failure: SeeLaterFailure) {
        switch failure {
        case .transport:
            self = .offline
        case .status(let status, _):
            self = .unexpected("SeeLater answered \(status).")
        case .decoding, .encoding, .invalidURL, .notHTTP:
            self = .unexpected("SeeLater's answer was not understood.")
        }
    }

    init(endpointError: any Error) {
        if let failure = Self.failure(in: endpointError) {
            self.init(failure)
        } else {
            self = .unexpected("SeeLater refused to register this iPhone.")
        }
    }

    private static func failure(in error: any Error) -> SeeLaterFailure? {
        switch error {
        case DevicesRegisterError.unexpected(let failure):
            failure
        case TokensCreateError.unexpected(let failure):
            failure
        default:
            nil
        }
    }
}
