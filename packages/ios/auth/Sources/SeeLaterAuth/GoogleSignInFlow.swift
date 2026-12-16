import CryptoKit
import Foundation
import SeeLaterAPI
import SeeLaterPlatform

public struct GoogleSignInFlow: Sendable {
    public static let callbackScheme = "seelater"
    static let errorParameter = "signin"
    static let codeParameter = "code"

    let apiBaseURL: URL
    let credentials: CredentialStore
    let makeSession: @Sendable () -> URLSession

    public init(
        apiBaseURL: URL,
        credentials: CredentialStore,
        makeSession: @escaping @Sendable () -> URLSession = {
            URLSession(configuration: .ephemeral)
        }
    ) {
        self.apiBaseURL = apiBaseURL
        self.credentials = credentials
        self.makeSession = makeSession
    }

    @MainActor
    public func signIn(
        deviceName: String,
        using authenticator: some WebAuthenticating
    ) async throws(SignInError) -> DeviceCredentials {
        let verifier = Self.makeVerifier()
        let start = startURL(codeChallenge: Self.challenge(of: verifier))
        let callback = try await Self.authenticate(with: authenticator, url: start)
        let code = try Self.handoffCode(in: callback)
        let session = makeSession()
        defer { session.finishTasksAndInvalidate() }
        let client = SeeLaterClient(baseURL: apiBaseURL, session: session, token: { nil })
        let created = try await Self.exchange(
            client,
            code: code,
            verifier: verifier,
            deviceName: deviceName
        )
        do {
            try credentials.save(created)
        } catch {
            throw .keychain
        }
        return created
    }

    func startURL(codeChallenge: String) -> URL {
        apiBaseURL.appending(path: "auth/google/start").appending(queryItems: [
            URLQueryItem(name: "app", value: "ios"),
            URLQueryItem(name: "codeChallenge", value: codeChallenge),
        ])
    }

    static func makeVerifier() -> String {
        var generator = SystemRandomNumberGenerator()
        let bytes = (0..<32).map { _ in UInt8.random(in: .min ... .max, using: &generator) }
        return Base64URL.encode(Data(bytes))
    }

    static func challenge(of verifier: String) -> String {
        Base64URL.encode(Data(SHA256.hash(data: Data(verifier.utf8))))
    }

    @MainActor
    static func authenticate(
        with authenticator: some WebAuthenticating,
        url: URL
    ) async throws(SignInError) -> URL {
        do {
            return try await authenticator.authenticate(url: url, callbackScheme: callbackScheme)
        } catch {
            switch error {
            case .cancelled:
                throw .cancelled
            case .failed(let detail):
                throw .unexpected(detail)
            }
        }
    }

    static func handoffCode(in callback: URL) throws(SignInError) -> String {
        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let value = { (name: String) in items.first { $0.name == name }?.value }
        if let failure = value(errorParameter) {
            throw SignInError(googleCallbackError: failure)
        }
        guard let code = value(codeParameter), !code.isEmpty else {
            throw .unexpected("Google's answer was not understood.")
        }
        return code
    }

    static func exchange(
        _ client: SeeLaterClient,
        code: String,
        verifier: String,
        deviceName: String
    ) async throws(SignInError) -> DeviceCredentials {
        let body = GoogleExchange(code: code, codeVerifier: verifier, deviceName: deviceName)
        let token: CreatedApiToken
        do {
            token = try await client.signIn.googleExchange(body)
        } catch {
            switch error {
            case .notFound:
                throw .expired
            case .rateLimited:
                throw .rateLimited
            case .unexpected(let failure):
                throw SignInError(failure)
            }
        }
        guard let deviceID = token.deviceId else {
            throw .unexpected("SeeLater answered without a device.")
        }
        return DeviceCredentials(deviceID: deviceID, tokenID: token.id, token: token.token)
    }
}

extension SignInError {
    init(googleCallbackError code: String) {
        switch code {
        case "google_denied":
            self = .cancelled
        case "google_expired":
            self = .expired
        case "google_not_allowed":
            self = .googleNotAllowed
        default:
            self = .unexpected("Google sign-in didn't finish. Try again.")
        }
    }
}
