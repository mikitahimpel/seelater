import StashAuth
import StashCapture
import StashDigest
import StashLinks
import StashOpenTabs
import StashPlatform
import StashUI
import SwiftUI

@main
struct StashApp: App {
    /// With `-demo`: dark mode whatever the simulator's setting, for the UI tests' dark
    /// screenshots (setting the simulator's appearance from a test does not reach the app).
    static let darkArgument = "-dark"
    /// With `-demo`: Undo stays 30 seconds, so a UI test on a slow simulator can still reach it.
    static let longUndoArgument = "-long-undo"
    /// With `-demo`: 200 links in the Inbox, to check that a long list scrolls smoothly.
    static let manyArgument = "-many"
    /// Open now on a stand-in for the on-device model (it names the demo tabs by topic after a
    /// moment), for a simulator without Apple Intelligence.
    static let standInTopicsArgument = "-stand-in-topics"
    /// Open now without the model, as on an iPhone that has none: groups by site.
    static let noTopicsArgument = "-no-topics"
    /// With `-demo`: an empty Inbox, for its well.
    static let emptyArgument = "-empty"
    /// With `-demo`: offer the clipboard's link as a banner (`xcrun simctl pbcopy` fills it).
    static let copiedLinkArgument = "-copied-link"
    /// With `-demo`: Today's one-time "Ask Claude about your links" card.
    static let claudeOnboardingArgument = "-claude-onboarding"
    /// Shows the share sheet's view alone, saved, for screenshots (`-share-preview`).
    static let sharePreviewArgument = "-share-preview"
    /// The launch argument that keeps the sign-in screen's rings still, for the UI tests and
    /// agent-device: XCTest waits for an idle app, and the drifting rings never are (`-still`).
    static let stillArgument = "-still"
    /// The launch argument that opens the sign-in screen on an invented account whose Google
    /// button signs in at once, into the demo links: to walk the sign-in's departure in the
    /// simulator without a passkey (`-sign-in-demo`).
    static let signInDemoArgument = "-sign-in-demo"

    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel.make()

    @Environment(\.scenePhase) private var scenePhase

    init() {
        // The lists draw their own well for pull to refresh.
        SystemRefreshIndicator.hide()
    }

    private var isSignInDemo: Bool {
        ProcessInfo.processInfo.arguments.contains(Self.signInDemoArgument)
    }

    /// Whether the sign-in screen's rings drift: not for the UI tests and agent-device.
    static var animatesSignIn: Bool {
        !ProcessInfo.processInfo.arguments.contains(stillArgument)
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if ProcessInfo.processInfo.arguments.contains(Self.sharePreviewArgument) {
                    ShareView(phase: .saved(.uploading), done: {})
                } else if AppServices.isDemo {
                    demoRoot
                } else if isSignInDemo {
                    DemoSignInRootView()
                } else {
                    appRoot
                }
            }
            .environment(\.coverSiteIcon) { page in
                await SiteIconLoader.shared.icon(forPage: page)
            }
            .onOpenURL { url in
                _ = AppServices.router.handle(url)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            // Leaving the front is the last chance to ask for the next background refresh.
            guard phase == .background else {
                return
            }
            AppServices.today.scheduleRefresh()
        }
    }

    @ViewBuilder private var demoRoot: some View {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains(CoverGalleryView.argument) {
            CoverGalleryView()
        } else {
            DemoRootView()
        }
        #else
        DemoRootView()
        #endif
    }

    @ViewBuilder private var appRoot: some View {
        switch model {
        case .success(let model):
            RootView(model: model)
        case .failure(let error):
            ContentUnavailableView(
                "SeeLater can't start",
                systemImage: "exclamationmark.triangle",
                description: Text(String(describing: error))
            )
        }
    }
}

/// The signed-in screens on the demo session. Its Account tab says what this launch is and has
/// the evening reminder, which works on the samples.
struct DemoRootView: View {
    /// How long Undo stays with `-long-undo`.
    private static let longUndoWindow: Duration = .seconds(30)
    /// How many links `-many` shows.
    private static let manyLinks = 200

    @State private var session = SignedInSession.demo(
        todayWiring: AppServices.today,
        undoWindow: Self.has(StashApp.longUndoArgument)
            ? Self.longUndoWindow
            : LinksModel.defaultUndoWindow,
        linkCount: Self.linkCount,
        tabGrouping: Self.tabGrouping,
        offersCopiedLink: Self.has(StashApp.copiedLinkArgument),
        offersClaudeOnboarding: Self.has(StashApp.claudeOnboardingArgument)
    )

    /// An account that signs nobody out: the demo has no server.
    @State private var account = AccountModel(
        flow: SignInFlow(
            apiBaseURL: URL(string: "https://example.com/api")!,
            relyingPartyID: "example.com",
            credentials: CredentialStore(secrets: InMemorySecretStore())
        ),
        store: CredentialStore(secrets: InMemorySecretStore()),
        apiBaseURL: URL(string: "https://example.com/api")!
    )

    private static var tabGrouping: any TabGrouping {
        if has(StashApp.noTopicsArgument) {
            return UnavailableTabGrouping()
        }
        if has(StashApp.standInTopicsArgument) {
            return SampleTabs.groupingModel(delay: standInDelay)
        }
        return OnDeviceTabGrouping()
    }

    /// How long the stand-in model thinks, long enough to see the list first and the groups arrive.
    private static let standInDelay: Duration = .seconds(2)

    private static var linkCount: Int? {
        if has(StashApp.emptyArgument) {
            return 0
        }
        return has(StashApp.manyArgument) ? manyLinks : nil
    }

    var body: some View {
        SignedInView(session: session, router: AppServices.router) {
            AccountView(
                account: account,
                profile: session.accountProfile,
                waitingUploads: 0,
                webURL: URL(string: "https://example.com")!,
                connectorURL: URL(string: "https://example.com/mcp")!,
                focus: AppServices.router.accountFocus
            ) {
                ReminderSettingsView(model: AppServices.today.reminder)
                LinkOpeningSection()
            }
        }
        .preferredColorScheme(Self.has(StashApp.darkArgument) ? .dark : nil)
    }

    private static func has(_ argument: String) -> Bool {
        ProcessInfo.processInfo.arguments.contains(argument)
    }
}

/// The sign-in screen on an invented account with no server. Its Google button signs in at
/// once, so the departure and the demo links behind it can be walked; the passkey button fails,
/// as there is no server.
struct DemoSignInRootView: View {
    private static let webURL = URL(string: "https://example.com")!

    @State private var isSignedIn = false
    @State private var account = AccountModel(
        flow: SignInFlow(
            apiBaseURL: URL(string: "https://example.com/api")!,
            relyingPartyID: "example.com",
            credentials: CredentialStore(secrets: InMemorySecretStore())
        ),
        store: CredentialStore(secrets: InMemorySecretStore()),
        apiBaseURL: URL(string: "https://example.com/api")!
    )

    var body: some View {
        SignInGate(isSignedIn: isSignedIn) { isLeaving in
            SignInView(
                account: account,
                deviceName: "Demo iPhone",
                webURL: Self.webURL,
                signInWithGoogle: { isSignedIn = true },
                animatesBackground: StashApp.animatesSignIn,
                isLeaving: isLeaving
            )
        } app: {
            DemoRootView()
        }
    }
}

/// Sign-in until this iPhone has a device token, then Today, the Inbox, Open now, Account and
/// search.
struct RootView: View {
    let model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        SignInGate(isSignedIn: model.account.isSignedIn) { isLeaving in
            SignInView(
                account: model.account,
                deviceName: DeviceInfo.defaultName,
                webURL: model.configuration.webURL,
                signInWithGoogle: signInWithGoogle,
                animatesBackground: StashApp.animatesSignIn,
                isLeaving: isLeaving
            )
        } app: {
            signedIn
        }
        .task(id: model.account.credentials?.tokenID) {
            await model.refresh()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else {
                return
            }
            Task { await model.refresh() }
        }
    }

    /// `nil` where the account offers no Google sign-in, so the button says it is coming soon.
    private var signInWithGoogle: SignInView.GoogleSignIn? {
        guard model.account.canSignInWithGoogle else {
            return nil
        }
        let account = model.account
        return {
            await account.signInWithGoogle(
                deviceName: DeviceInfo.defaultName,
                using: SystemWebAuthenticator()
            )
        }
    }

    @ViewBuilder private var signedIn: some View {
        if let session = model.session {
            SignedInView(session: session, router: AppServices.router) {
                AccountView(
                    account: model.account,
                    profile: session.accountProfile,
                    waitingUploads: model.waitingUploads,
                    webURL: model.configuration.webURL,
                    connectorURL: model.configuration.mcpURL,
                    focus: AppServices.router.accountFocus
                ) {
                    ReminderSettingsView(model: AppServices.today.reminder)
                    LinkOpeningSection()
                }
            }
        } else {
            ProgressView()
        }
    }
}
