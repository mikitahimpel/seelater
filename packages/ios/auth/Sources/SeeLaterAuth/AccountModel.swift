import Foundation
import Observation
import SeeLaterAPI
import SeeLaterPlatform

@MainActor
@Observable
public final class AccountModel {
    public private(set) var credentials: DeviceCredentials?
    public private(set) var isSigningIn = false
    public private(set) var lastError: SignInError?
    @ObservationIgnored private var isBusy = false

    @ObservationIgnored private let flow: SignInFlow
    @ObservationIgnored private let googleFlow: GoogleSignInFlow?
    @ObservationIgnored private let store: CredentialStore
    @ObservationIgnored private let apiBaseURL: URL

    public init(
        flow: SignInFlow,
        googleFlow: GoogleSignInFlow? = nil,
        store: CredentialStore,
        apiBaseURL: URL
    ) {
        self.flow = flow
        self.googleFlow = googleFlow
        self.store = store
        self.apiBaseURL = apiBaseURL
        self.credentials = store.load()
    }

    public var isSignedIn: Bool {
        credentials != nil
    }

    public var canSignInWithGoogle: Bool {
        googleFlow != nil
    }

    public func signIn(deviceName: String, using authenticator: some PasskeyAuthenticating) async {
        await signingIn(showsProgress: true) { () async throws(SignInError) in
            try await flow.signIn(deviceName: deviceName, using: authenticator)
        }
    }

    public func signInWithGoogle(
        deviceName: String,
        using authenticator: some WebAuthenticating
    ) async {
        guard let googleFlow else {
            return
        }
        await signingIn(showsProgress: false) { () async throws(SignInError) in
            try await googleFlow.signIn(deviceName: deviceName, using: authenticator)
        }
    }

    private func signingIn(
        showsProgress: Bool,
        _ attempt: () async throws(SignInError) -> DeviceCredentials
    ) async {
        guard !isBusy else {
            return
        }
        isBusy = true
        isSigningIn = showsProgress
        lastError = nil
        defer {
            isBusy = false
            isSigningIn = false
        }
        do {
            credentials = try await attempt()
        } catch {
            lastError = error == .cancelled ? nil : error
        }
    }

    public func verify() async {
        guard let current = credentials else {
            return
        }
        let client = SeeLaterClient(baseURL: apiBaseURL, token: { current.token })
        do {
            _ = try await client.auth.me()
        } catch {
            if case .unauthorized = error {
                forget()
            }
        }
    }

    public func signOut() async {
        guard let current = credentials else {
            return
        }
        let client = SeeLaterClient(baseURL: apiBaseURL, token: { current.token })
        try? await client.tokens.revoke(id: current.tokenID)
        forget()
    }

    private func forget() {
        store.clear()
        credentials = nil
    }
}
