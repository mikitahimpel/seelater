import StashPlatform
import StashUI
import SwiftUI

/// The first screen, the brand's moment: the mark with its turned steps carried out over the
/// screen as rings, the promise under it as one block above the buttons, and the ways in:
/// Google, the passkey made on the web, and the web app for someone without an account. It is
/// dark in light and dark mode alike.
///
/// The mark is a toy: a tap sends a ripple of light out through the rings, and a finger dragged
/// around it turns them like a dial, with a tick every 7°. When the sign-in succeeds (`isLeaving`)
/// the rings sink into the core and the core's light opens over the screen; `SignInGate` then
/// brings the app up out of it.
public struct SignInView: View {
    /// Starts the Google sign-in. The app passes it once that flow exists; until then the
    /// button says it is coming soon.
    public typealias GoogleSignIn = @MainActor () async -> Void

    /// The side of the mark on this screen.
    private static let markSize: CGFloat = 128
    /// The mark and the words sit this far below the centre of the space over the buttons. The
    /// mark is the block's heaviest part and the rings fill the space above it, so centred
    /// exactly, the block looks high and the gap above the buttons empty.
    private static let opticalDrop: CGFloat = 24
    /// The buttons stay at the bottom of the screen; past this size they and the link would fill
    /// it, so their words stop growing here while the words above keep growing and scroll.
    private static let largestActionTextSize: DynamicTypeSize = .accessibility2
    /// The gap between the headline and the lead under it: closer than the headline's own
    /// lines are apart would merge them, wider would split the block.
    private static let headlineToLead: CGFloat = 12
    /// At the largest text sizes the words scroll; their top and bottom fade over this height
    /// instead of being cut. It matches the padding around the words, so nothing fades while
    /// they fit.
    private static let scrollFadeHeight: CGFloat = 24
    /// The finger turns the dial once it has moved this far; less is a tap.
    private static let dialStartDistance: CGFloat = 8
    /// Room around the mark that still catches the finger, so the dial is easy to take hold of.
    private static let markTouchMargin: CGFloat = 32
    /// While pressed, the mark sinks this much into the screen.
    private static let markPressedScale: CGFloat = 0.97
    /// The departure: the rings sink into the core, and as they reach it the core's light opens.
    private static let lightDelay: TimeInterval = 0.3
    private static let lightDuration: TimeInterval = 0.4
    /// How long the departure takes, until the screen is full of the core's light.
    public static let departureDuration: TimeInterval = lightDelay + lightDuration

    @Environment(\.authorizationController) private var authorizationController
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// The widest the words get: about 34 ems of body text, so on a wide screen they never run
    /// edge to edge. It grows with the text size.
    @ScaledMetric(relativeTo: .body) private var readingMeasure: CGFloat = 34 * 17

    let account: AccountModel
    let deviceName: String
    let webURL: URL
    let signInWithGoogle: GoogleSignIn?
    /// Whether the rings behind the mark drift. The app turns it off for UI automation.
    let animatesBackground: Bool
    /// The sign-in has succeeded and the screen plays its departure.
    let isLeaving: Bool

    /// Drives the entrance: the mark, the words and the buttons arrive in turn.
    @State private var appeared = false
    /// The mark's centre on screen, where the rings of the background turn around.
    @State private var markCenter: CGPoint?
    @State private var isSigningInWithGoogle = false
    @State private var showsGoogleComingSoon = false
    /// Counts the taps that start a sign-in, for their haptic.
    @State private var signInTaps = 0
    @State private var dial = MarkDial()
    @State private var isTouchingMark = false
    /// When the last tap on the mark sent its ripple; `nil` once the ripple has crossed.
    @State private var touchRippleStartedAt: Date?
    /// Counts the taps on the mark, for their haptic.
    @State private var markTaps = 0
    /// When the departure started; `nil` until the sign-in succeeds.
    @State private var departedAt: Date?

    public init(
        account: AccountModel,
        deviceName: String,
        webURL: URL,
        signInWithGoogle: GoogleSignIn? = nil,
        animatesBackground: Bool = true,
        isLeaving: Bool = false
    ) {
        self.account = account
        self.deviceName = deviceName
        self.webURL = webURL
        self.signInWithGoogle = signInWithGoogle
        self.animatesBackground = animatesBackground
        self.isLeaving = isLeaving
    }

    public var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                hero
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 32)
                    .padding(.top, 24 + Self.opticalDrop)
                    .padding(.bottom, 24)
            }
            // Centres the block while it is shorter than the space; it scrolls once it is not.
            .defaultScrollAnchor(.center, for: .alignment)
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
            .mask { scrollEdgeFade }
            actions
        }
        .background {
            TurnedStepsBackground(
                center: markCenter,
                markSize: Self.markSize,
                drifts: animatesBackground,
                dial: dial.turn,
                touchRippleStartedAt: touchRippleStartedAt,
                collapseStartedAt: departedAt
            )
                .ignoresSafeArea()
        }
        .overlay {
            CoreBloom(
                center: markCenter,
                startedAt: departedAt,
                delay: Self.lightDelay,
                duration: Self.lightDuration
            )
                .ignoresSafeArea()
        }
        .preferredColorScheme(.dark)
        .sensoryFeedback(.impact(weight: .light), trigger: signInTaps)
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.8), trigger: markTaps)
        .sensoryFeedback(.selection, trigger: dial.tick)
        .sensoryFeedback(trigger: isLeaving) { _, leaving in
            leaving ? .success : nil
        }
        .onChange(of: isLeaving) { _, leaving in
            if leaving {
                playDeparture()
            }
        }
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

    /// Opaque in the middle, fading to clear at the scroll area's top and bottom edges.
    private var scrollEdgeFade: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                .frame(height: Self.scrollFadeHeight)
            Color.black
            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: Self.scrollFadeHeight)
        }
    }

    private var hero: some View {
        VStack(spacing: 0) {
            AppMark(size: Self.markSize)
                .shadow(color: .black.opacity(0.5), radius: 24, y: 14)
                .onGeometryChange(for: CGPoint.self) { proxy in
                    let frame = proxy.frame(in: .global)
                    return CGPoint(x: frame.midX, y: frame.midY)
                } action: { center in
                    markCenter = center
                }
                .scaleEffect(isTouchingMark ? Self.markPressedScale : 1)
                .animation(.spring(duration: 0.25, bounce: 0), value: isTouchingMark)
                .padding(Self.markTouchMargin)
                .contentShape(.rect)
                .gesture(markGesture)
                .padding(-Self.markTouchMargin)
                .scaleEffect(appeared || reduceMotion ? 1 : 0.92)
                .entrance(appeared, step: 0, reduceMotion: reduceMotion)
            VStack(spacing: Self.headlineToLead) {
                // Both broken by hand into two even lines; at large text sizes each wraps again.
                Text("Save it now.\nSee it later.")
                    .stashText(.display)
                    .foregroundStyle(.white)
                    .accessibilityIdentifier("sign-in-headline")
                Text("Links and tabs from every device,\nin one calm place.")
                    .stashText(.lead)
                    .foregroundStyle(.white.opacity(0.6))
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: readingMeasure)
            .padding(.top, 40)
            .entrance(appeared, step: 1, reduceMotion: reduceMotion)
            .leaving(isLeaving)
        }
    }

    private var actions: some View {
        VStack(spacing: 12) {
            if let error = account.lastError {
                Text(error.message)
                    .stashText(.fine)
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
        .leaving(isLeaving)
    }

    private var googleButton: some View {
        Button(action: continueWithGoogle) {
            HStack(spacing: 10) {
                Image("GoogleG", bundle: .module)
                    .resizable()
                    .frame(width: 18, height: 18)
                    .accessibilityHidden(true)
                Text(isSigningInWithGoogle ? "Signing in…" : "Continue with Google")
            }
        }
        .buttonStyle(SignInButtonStyle(surface: .light))
        .disabled(isBusy)
        .accessibilityIdentifier("sign-in-google")
    }

    private var passkeyButton: some View {
        Button(action: signInWithPasskey) {
            Label(
                account.isSigningIn ? "Signing in…" : "Sign in with passkey",
                systemImage: "person.badge.key"
            )
        }
        .buttonStyle(SignInButtonStyle(surface: .glass))
        .disabled(isBusy)
        .accessibilityIdentifier("sign-in")
    }

    /// For someone without an account: accounts are made on the web, by the owner's invite.
    private var webLink: some View {
        Link(destination: webURL) {
            // One paragraph, so it wraps as a sentence at large text sizes.
            Text("No account yet? \(webLinkAction)")
                .foregroundStyle(.white.opacity(0.5))
                .multilineTextAlignment(.center)
                .stashText(.fine)
                .lineLimit(isAccessibilitySize ? nil : 1)
                .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .accessibilityIdentifier("sign-in-web")
    }

    private var webLinkAction: Text {
        Text("Open SeeLater on the web \(Image(systemName: "arrow.up.forward"))")
            .fontWeight(.medium)
            .foregroundStyle(BrandPalette.copper)
    }

    /// One line at the usual sizes; at the accessibility sizes the sentence may wrap.
    private var isAccessibilitySize: Bool {
        dynamicTypeSize.isAccessibilitySize
    }

    private var isBusy: Bool {
        account.isSigningIn || isSigningInWithGoogle
    }

    /// A finger on the mark: a tap ripples the rings, a drag around it turns them.
    private var markGesture: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .onChanged(touchMark)
            .onEnded(releaseMark)
    }

    private func touchMark(_ value: DragGesture.Value) {
        isTouchingMark = true
        guard let markCenter, distance(of: value) >= Self.dialStartDistance else {
            return
        }
        dial.drag(to: value.location, around: markCenter)
    }

    private func releaseMark(_ value: DragGesture.Value) {
        isTouchingMark = false
        dial.release()
        if distance(of: value) < Self.dialStartDistance {
            rippleThroughRings()
        }
    }

    private func distance(of value: DragGesture.Value) -> CGFloat {
        hypot(value.translation.width, value.translation.height)
    }

    /// Starts a ripple and clears it once it has crossed the rings, so a still screen goes idle
    /// again.
    private func rippleThroughRings() {
        markTaps += 1
        let start = Date.now
        touchRippleStartedAt = start
        Task {
            try? await Task.sleep(for: .seconds(TurnedStepsBackground.touchRippleDuration))
            if touchRippleStartedAt == start {
                touchRippleStartedAt = nil
            }
        }
    }

    /// The rings sink into the core, and the core's light opens over the screen. With Reduce
    /// Motion nothing moves; the gate crossfades to the app.
    private func playDeparture() {
        guard !reduceMotion else {
            return
        }
        departedAt = .now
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
    /// Fades out quickly when the screen leaves, so only the mark and its light remain.
    func leaving(_ isLeaving: Bool) -> some View {
        self
            .opacity(isLeaving ? 0 : 1)
            .animation(.easeOut(duration: 0.2), value: isLeaving)
    }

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
