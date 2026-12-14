import CryptoKit
import Foundation
import StashAPI
import StashPlatform

/// Signs this iPhone in with Google: the api's Google sign-in runs in a system web sheet, ends at
/// the app's callback URL with a one-time code, and the code and a PKCE verifier the app kept in
/// memory buy an `ios` device and its API token. No web session is left behind, and from then on
/// the app and its extensions use the device token only, as after a passkey sign-in.
///
/// The verifier never leaves this call until the exchange, so a code caught on the way (another
/// app with the same URL scheme) is worth nothing without it.
public struct GoogleSignInFlow: Sendable {
    /// The scheme of the api's `appCallbackUrl` (`seelater://auth/google`).
    public static let callbackScheme = "seelater"
    /// The `GoogleCallbackError` query parameter and the code's, as the api writes them.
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
        let client = StashClient(baseURL: apiBaseURL, session: session, token: { nil })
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

    /// `GET /auth/google/start?app=ios&codeChallenge=…` on the api.
    func startURL(codeChallenge: String) -> URL {
        apiBaseURL.appending(path: "auth/google/start").appending(queryItems: [
            URLQueryItem(name: "app", value: "ios"),
            URLQueryItem(name: "codeChallenge", value: codeChallenge),
        ])
    }

    /// 32 random bytes, base64url: 43 characters, as PKCE asks.
    static func makeVerifier() -> String {
        var generator = SystemRandomNumberGenerator()
        let bytes = (0..<32).map { _ in UInt8.random(in: .min ... .max, using: &generator) }
        return Base64URL.encode(Data(bytes))
    }

    /// The S256 challenge: base64url of the verifier's SHA-256.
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

    /// The code of the callback URL, or the sign-in's error.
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
        _ client: StashClient,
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
                // The code was used or lapsed on the way: a new sign-in gets a new one.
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
    /// The api's `GoogleCallbackError` codes, as the callback URL carries them.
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
