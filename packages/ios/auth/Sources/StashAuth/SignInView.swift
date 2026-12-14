import StashPlatform
import StashUI
import SwiftUI

/// The first screen, the brand's moment: the mark in the upper third with its turned steps
/// carried out over the screen as rings, the promise under it, and the ways in at the bottom:
/// Google, the passkey made on the web, and the web app for someone without an account. It is
/// dark in light and dark mode alike.
public struct SignInView: View {
    /// Starts the Google sign-in. The app passes it once that flow exists; until then the
    /// button says it is coming soon.
    public typealias GoogleSignIn = @MainActor () async -> Void

    /// The side of the mark on this screen.
    private static let markSize: CGFloat = 112
    /// The mark's top edge sits this share of the free height below the top of the screen.
    private static let markTopShare: CGFloat = 0.14
    /// The buttons stay at the bottom of the screen; past this size they and the link would fill
    /// it, so their words stop growing here while the words above keep growing and scroll.
    private static let largestActionTextSize: DynamicTypeSize = .accessibility2

    @Environment(\.authorizationController) private var authorizationController
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let account: AccountModel
    let deviceName: String
    let webURL: URL
    let signInWithGoogle: GoogleSignIn?
    /// Whether the rings behind the mark drift. The app turns it off for UI automation.
    let animatesBackground: Bool

    /// Drives the entrance: the mark, the words and the buttons arrive in turn.
    @State private var appeared = false
    /// The mark's centre on screen, where the rings of the background turn around.
    @State private var markCenter: CGPoint?
    @State private var isSigningInWithGoogle = false
    @State private var showsGoogleComingSoon = false
    /// Counts the taps that start a sign-in, for their haptic.
    @State private var signInTaps = 0

    public init(
        account: AccountModel,
        deviceName: String,
        webURL: URL,
        signInWithGoogle: GoogleSignIn? = nil,
        animatesBackground: Bool = true
    ) {
        self.account = account
        self.deviceName = deviceName
        self.webURL = webURL
        self.signInWithGoogle = signInWithGoogle
        self.animatesBackground = animatesBackground
    }

    public var body: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                ScrollView {
                    hero(topSpace: proxy.size.height * Self.markTopShare)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 32)
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicators(.hidden)
                actions
            }
        }
        .background {
            TurnedStepsBackground(
                center: markCenter,
                markSize: Self.markSize,
                drifts: animatesBackground
            )
                .ignoresSafeArea()
        }
        .preferredColorScheme(.dark)
        .sensoryFeedback(.impact(weight: .light), trigger: signInTaps)
        .sensoryFeedback(trigger: account.lastError) { _, error in
            error == nil ? nil : .error
        }
        .alert("Coming soon", isPresented: $showsGoogleComingSoon) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Signing in with Google is on its way. Use your passkey for now.")
        }
        .onAppear(perform: playEntrance)
    }

    private func hero(topSpace: CGFloat) -> some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: topSpace)
            AppMark(size: Self.markSize)
                .shadow(color: .black.opacity(0.5), radius: 24, y: 14)
                .onGeometryChange(for: CGPoint.self) { proxy in
                    let frame = proxy.frame(in: .global)
                    return CGPoint(x: frame.midX, y: frame.midY)
                } action: { center in
                    markCenter = center
                }
                .scaleEffect(appeared || reduceMotion ? 1 : 0.92)
                .entrance(appeared, step: 0, reduceMotion: reduceMotion)
            VStack(spacing: 12) {
                Text("Save it now.\nSee it later.")
                    .font(.system(.largeTitle, weight: .bold))
                    .foregroundStyle(.white)
                    .accessibilityIdentifier("sign-in-headline")
                Text("Links and tabs from every device, in one calm place.")
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.68))
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .background { textBackdrop }
            .padding(.top, 44)
            .entrance(appeared, step: 1, reduceMotion: reduceMotion)
        }
    }

    /// The field's own dark under the words, soft at the edges, so no ring line runs through a
    /// letter while the rings still show around the text.
    private var textBackdrop: some View {
        Ellipse()
            .fill(BrandPalette.fieldBottom.opacity(0.85))
            .padding(.horizontal, -28)
            .padding(.vertical, -20)
            .blur(radius: 24)
            .accessibilityHidden(true)
    }

    private var actions: some View {
        VStack(spacing: 12) {
            if let error = account.lastError {
                Text(error.message)
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.75))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 4)
                    .transition(.opacity)
                    .accessibilityIdentifier("sign-in-error")
            }
            googleButton
            passkeyButton
            webLink
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .dynamicTypeSize(...Self.largestActionTextSize)
        .animation(.smooth(duration: 0.3), value: account.lastError)
        .entrance(appeared, step: 2, reduceMotion: reduceMotion)
    }

    private var googleButton: some View {
        Button(action: continueWithGoogle) {
            HStack(spacing: 10) {
                Image("GoogleG", bundle: .module)
                    .resizable()
                    .frame(width: 18, height: 18)
                    .accessibilityHidden(true)
                Text(isSigningInWithGoogle ? "Signing in…" : "Continue with Google")
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 6)
        }
        .buttonStyle(LightCapsuleButtonStyle())
        .disabled(isBusy)
        .accessibilityIdentifier("sign-in-google")
    }

    private var passkeyButton: some View {
        Button(action: signInWithPasskey) {
            Label(
                account.isSigningIn ? "Signing in…" : "Sign in with passkey",
                systemImage: "person.badge.key"
            )
            .font(.body.weight(.semibold))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glass)
        .controlSize(.large)
        .tint(.white)
        .disabled(isBusy)
        .accessibilityIdentifier("sign-in")
    }

    /// For someone without an account: accounts are made on the web, by the owner's invite.
    private var webLink: some View {
        Link(destination: webURL) {
            // One paragraph, so it wraps as a sentence at large text sizes.
            Text("No account yet? \(webLinkAction)")
                .foregroundStyle(.white.opacity(0.68))
                .multilineTextAlignment(.center)
                .font(.subheadline.weight(.medium))
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .accessibilityIdentifier("sign-in-web")
    }

    private var webLinkAction: Text {
        Text("Open SeeLater on the web \(Image(systemName: "arrow.up.forward"))")
            .foregroundStyle(BrandPalette.copper)
    }

    private var isBusy: Bool {
        account.isSigningIn || isSigningInWithGoogle
    }

    private func playEntrance() {
        guard !appeared else { return }
        appeared = true
    }

    private func signInWithPasskey() {
        signInTaps += 1
        let authenticator = SystemPasskeyAuthenticator(controller: authorizationController)
        Task {
            await account.signIn(deviceName: deviceName, using: authenticator)
        }
    }

    private func continueWithGoogle() {
        signInTaps += 1
        guard let signInWithGoogle else {
            showsGoogleComingSoon = true
            return
        }
        isSigningInWithGoogle = true
        Task {
            await signInWithGoogle()
            isSigningInWithGoogle = false
        }
    }
}

private extension View {
    /// Rises and fades in after the steps before it. With Reduce Motion it only fades.
    func entrance(_ appeared: Bool, step: Int, reduceMotion: Bool) -> some View {
        let stagger = 0.12
        let rise: CGFloat = reduceMotion ? 0 : 16
        return self
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : rise)
            .animation(
                .spring(duration: 0.7, bounce: 0).delay(0.1 + Double(step) * stagger),
                value: appeared
            )
    }
}
