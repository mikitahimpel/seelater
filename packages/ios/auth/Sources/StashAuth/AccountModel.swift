import Foundation
import Observation
import StashAPI
import StashPlatform

/// Whether this iPhone is signed in, for the app's screens.
@MainActor
@Observable
public final class AccountModel {
    public private(set) var credentials: DeviceCredentials?
    /// A passkey sign-in is running. The sign-in screen shows a Google sign-in's progress on
    /// its own button, so this stays false for one.
    public private(set) var isSigningIn = false
    public private(set) var lastError: SignInError?
    /// Either sign-in is running: one at a time.
    @ObservationIgnored private var isBusy = false

    @ObservationIgnored private let flow: SignInFlow
    @ObservationIgnored private let googleFlow: GoogleSignInFlow?
    @ObservationIgnored private let store: CredentialStore
    @ObservationIgnored private let apiBaseURL: URL

    /// `googleFlow` is `nil` where Sign in with Google is not offered (`canSignInWithGoogle`).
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

    /// Signs in with Google in a system web sheet. Does nothing where Google is not offered.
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

    /// Runs one sign-in at a time and keeps its outcome. A cancel shows no error.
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

    /// Asks the api whether the token still works. A revoked token, or a device removed in
    /// Settings → Devices, signs this iPhone out; being offline changes nothing.
    public func verify() async {
        guard let current = credentials else {
            return
        }
        let client = StashClient(baseURL: apiBaseURL, token: { current.token })
        do {
            _ = try await client.auth.me()
        } catch {
            if case .unauthorized = error {
                forget()
            }
        }
    }

    /// Revokes this iPhone's token and forgets it. The device stays in Settings → Devices, where
    /// it can be removed.
    public func signOut() async {
        guard let current = credentials else {
            return
        }
        let client = StashClient(baseURL: apiBaseURL, token: { current.token })
        try? await client.tokens.revoke(id: current.tokenID)
        forget()
    }

    private func forget() {
        store.clear()
        credentials = nil
    }
}
