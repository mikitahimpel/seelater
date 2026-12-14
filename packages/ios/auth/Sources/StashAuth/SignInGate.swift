import SwiftUI

/// The sign-in screen until the account signs in, then the app. When a sign-in succeeds, the
/// sign-in screen stays up for its departure (its rings sink into the core and the core's light
/// opens over the screen), and the app comes up out of that light. With Reduce Motion the two
/// only crossfade.
public struct SignInGate<SignIn: View, App: View>: View {
    /// The app grows from this size to full as it comes out of the light.
    private static var arrivalScale: CGFloat { 0.94 }
    private static var arrivalDuration: TimeInterval { 0.4 }
    /// The app is built only once the light covers the screen: building it takes the main
    /// thread for a moment, which would freeze the departure halfway. This pause lets that first
    /// layout finish before the app comes up.
    private static var buildPause: Duration { .milliseconds(80) }

    let isSignedIn: Bool
    /// The sign-in screen, told whether it is leaving.
    let signIn: (_ isLeaving: Bool) -> SignIn
    let app: () -> App

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsSignIn: Bool
    @State private var showsApp: Bool
    @State private var appArrived: Bool

    public init(
        isSignedIn: Bool,
        @ViewBuilder signIn: @escaping (_ isLeaving: Bool) -> SignIn,
        @ViewBuilder app: @escaping () -> App
    ) {
        self.isSignedIn = isSignedIn
        self.signIn = signIn
        self.app = app
        _showsSignIn = State(initialValue: !isSignedIn)
        _showsApp = State(initialValue: isSignedIn)
        _appArrived = State(initialValue: isSignedIn)
    }

    public var body: some View {
        ZStack {
            if showsApp && isSignedIn {
                app()
                    .scaleEffect(appArrived || reduceMotion ? 1 : Self.arrivalScale)
                    .opacity(appArrived ? 1 : 0)
            }
            if showsSignIn {
                signIn(isSignedIn)
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .onChange(of: isSignedIn) { _, signedIn in
            if signedIn {
                Task { await bringTheAppOut() }
            } else {
                showsSignIn = true
                showsApp = false
                appArrived = false
            }
        }
    }

    /// Waits for the sign-in screen's departure, builds the app under its light, then lets the
    /// sign-in screen go and brings the app up.
    private func bringTheAppOut() async {
        if !reduceMotion {
            try? await Task.sleep(for: .seconds(SignInView.departureDuration))
        }
        showsApp = true
        try? await Task.sleep(for: Self.buildPause)
        withAnimation(.smooth(duration: Self.arrivalDuration)) {
            showsSignIn = false
            appArrived = true
        }
    }
}
