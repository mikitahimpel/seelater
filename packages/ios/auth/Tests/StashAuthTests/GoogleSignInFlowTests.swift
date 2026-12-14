import CryptoKit
import Foundation
import StashAPI
import StashPlatform
import Synchronization
import Testing
@testable import StashAuth

/// A web sheet that answers with a callback URL made from the start URL it was opened on.
final class FakeWebAuthenticator: WebAuthenticating {
    let opened = Mutex<[(URL, String)]>([])
    let answer: @Sendable (URL) -> Result<URL, WebAuthenticationError>

    init(answer: @escaping @Sendable (URL) -> Result<URL, WebAuthenticationError>) {
        self.answer = answer
    }

    @MainActor
    func authenticate(url: URL, callbackScheme: String) async throws(WebAuthenticationError)
        -> URL
    {
        opened.withLock { $0.append((url, callbackScheme)) }
        return try answer(url).get()
    }

    /// The challenge the flow put on the start URL.
    var challenge: String? {
        let url = opened.withLock { $0.first?.0 }
        let items = url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }
        return items?.queryItems?.first { $0.name == "codeChallenge" }?.value
    }
}

@Sendable private func callback(_ query: String) -> Result<URL, WebAuthenticationError> {
    .success(URL(string: "seelater://auth/google?\(query)")!)
}

// These share `StubAPI` with the passkey flow's tests, so they run in that serialized suite.
extension SignInFlowTests {
    func makeGoogleFlow(store: CredentialStore) -> GoogleSignInFlow {
        GoogleSignInFlow(
            apiBaseURL: URL(string: "https://stash.example.com/api")!,
            credentials: store,
            makeSession: { StubAPI.session() }
        )
    }

    @Test func googleOpensTheStartPageAndTradesTheCodeForADeviceToken() async throws {
        StubAPI.reset(["POST /api/auth/google/exchange": (201, Self.token)])
        let store = CredentialStore(secrets: InMemorySecretStore())
        let sheet = FakeWebAuthenticator { _ in callback("code=synthetic-handoff-code") }

        let credentials = try await makeGoogleFlow(store: store)
            .signIn(deviceName: "iPhone", using: sheet)

        #expect(credentials.token == "synthetic-token")
        #expect(credentials.deviceID == DeviceID("device-1"))
        #expect(credentials.tokenID == ApiTokenID("token-1"))
        #expect(store.load() == credentials)
        let (start, scheme) = try #require(sheet.opened.withLock { $0.first })
        #expect(scheme == "seelater")
        #expect(start.host() == "stash.example.com")
        #expect(start.path() == "/api/auth/google/start")
        #expect(start.query()?.hasPrefix("app=ios&codeChallenge=") == true)
        #expect(StubAPI.asked.withLock { $0 } == ["POST /api/auth/google/exchange"])
    }

    @Test func googleSendsTheVerifierOfTheChallenge() {
        let verifier = GoogleSignInFlow.makeVerifier()
        #expect(verifier.count == 43)
        #expect(verifier.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" })
        #expect(GoogleSignInFlow.makeVerifier() != verifier)
        // RFC 7636, appendix B.
        let rfcVerifier = "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"
        #expect(
            GoogleSignInFlow.challenge(of: rfcVerifier)
                == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM"
        )
    }

    @Test func googleShowsWhyTheCallbackRefused() async {
        let cases: [(String, SignInError)] = [
            ("signin=google_not_allowed", .googleNotAllowed),
            ("signin=google_expired", .expired),
            ("signin=google_denied", .cancelled),
            ("signin=google_failed", .unexpected("Google sign-in didn't finish. Try again.")),
            ("other=1", .unexpected("Google's answer was not understood.")),
        ]
        for (query, expected) in cases {
            StubAPI.reset([:])
            let store = CredentialStore(secrets: InMemorySecretStore())
            let sheet = FakeWebAuthenticator { _ in callback(query) }
            await #expect(throws: expected) {
                try await makeGoogleFlow(store: store).signIn(deviceName: "iPhone", using: sheet)
            }
            #expect(store.load() == nil)
            #expect(StubAPI.asked.withLock { $0 }.isEmpty)
        }
    }

    @Test func googleClosedSheetIsACancel() async {
        StubAPI.reset([:])
        let sheet = FakeWebAuthenticator { _ in .failure(.cancelled) }
        await #expect(throws: SignInError.cancelled) {
            try await makeGoogleFlow(store: CredentialStore(secrets: InMemorySecretStore()))
                .signIn(deviceName: "iPhone", using: sheet)
        }
    }

    @Test func googleUsedCodeAsksToStartAgain() async {
        StubAPI.reset([
            "POST /api/auth/google/exchange": (
                404, #"{"_tag":"NotFound","resource":"handoff","id":"code"}"#
            ),
        ])
        let store = CredentialStore(secrets: InMemorySecretStore())
        let sheet = FakeWebAuthenticator { _ in callback("code=synthetic-handoff-code") }
        await #expect(throws: SignInError.expired) {
            try await makeGoogleFlow(store: store).signIn(deviceName: "iPhone", using: sheet)
        }
        #expect(store.load() == nil)
    }

    @Test func accountModelSignsInWithGoogleAndShowsTheRefusal() async {
        let store = CredentialStore(secrets: InMemorySecretStore())
        let apiBaseURL = URL(string: "https://stash.example.com/api")!
        let account = AccountModel(
            flow: makeFlow(store: store),
            googleFlow: makeGoogleFlow(store: store),
            store: store,
            apiBaseURL: apiBaseURL
        )
        #expect(account.canSignInWithGoogle)

        StubAPI.reset([:])
        let refused = FakeWebAuthenticator { _ in callback("signin=google_not_allowed") }
        await account.signInWithGoogle(deviceName: "iPhone", using: refused)
        #expect(account.lastError == .googleNotAllowed)
        #expect(!account.isSignedIn)

        StubAPI.reset(["POST /api/auth/google/exchange": (201, Self.token)])
        let sheet = FakeWebAuthenticator { _ in callback("code=synthetic-handoff-code") }
        await account.signInWithGoogle(deviceName: "iPhone", using: sheet)
        #expect(account.lastError == nil)
        #expect(account.isSignedIn)

        let passkeyOnly = AccountModel(
            flow: makeFlow(store: store),
            store: store,
            apiBaseURL: apiBaseURL
        )
        #expect(!passkeyOnly.canSignInWithGoogle)
    }

    /// The sign-in screen shows a Google sign-in's progress on the Google button; the passkey
    /// button keeps its words.
    @Test func accountModelShowsNoPasskeyProgressDuringGoogle() async {
        let store = CredentialStore(secrets: InMemorySecretStore())
        let account = AccountModel(
            flow: makeFlow(store: store),
            googleFlow: makeGoogleFlow(store: store),
            store: store,
            apiBaseURL: URL(string: "https://stash.example.com/api")!
        )
        StubAPI.reset(["POST /api/auth/google/exchange": (201, Self.token)])
        let passkeyProgress = Mutex<Bool?>(nil)
        let sheet = FakeWebAuthenticator { _ in
            let shown = MainActor.assumeIsolated { account.isSigningIn }
            passkeyProgress.withLock { $0 = shown }
            return callback("code=synthetic-handoff-code")
        }

        await account.signInWithGoogle(deviceName: "iPhone", using: sheet)

        #expect(passkeyProgress.withLock { $0 } == false)
        #expect(account.isSignedIn)
    }
}
