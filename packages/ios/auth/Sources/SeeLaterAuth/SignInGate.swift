import SwiftUI

public struct SignInGate<SignIn: View, App: View>: View {
    private static var arrivalScale: CGFloat { 0.94 }
    private static var arrivalDuration: TimeInterval { 0.4 }
    private static var buildPause: Duration { .milliseconds(80) }

    let isSignedIn: Bool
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
