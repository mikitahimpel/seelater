import SeeLaterAuth
import SeeLaterCapture
import SeeLaterCrashReporting
import SeeLaterDigest
import SeeLaterLinks
import SeeLaterOpenTabs
import SeeLaterPlatform
import SeeLaterUI
import SwiftUI

@main
struct SeeLaterApp: App {
    static let darkArgument = "-dark"
    static let longUndoArgument = "-long-undo"
    static let manyArgument = "-many"
    static let standInTopicsArgument = "-stand-in-topics"
    static let noTopicsArgument = "-no-topics"
    static let emptyArgument = "-empty"
    static let copiedLinkArgument = "-copied-link"
    static let claudeOnboardingArgument = "-claude-onboarding"
    static let sharePreviewArgument = "-share-preview"
    static let stillArgument = "-still"
    static let signInDemoArgument = "-sign-in-demo"

    // Stored properties initialise in declaration order: this runs before the model below is made.
    private let crashReporting: Void = CrashReporting.start(.app)
    // Before anything reads the clock, so the demo's sample dates hang off the fixed morning.
    private let demoClock: Void = AppServices.fixDemoClock()

    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel.make()

    @Environment(\.scenePhase) private var scenePhase

    init() {
        SystemRefreshIndicator.hide()
    }

    private var isSignInDemo: Bool {
        ProcessInfo.processInfo.arguments.contains(Self.signInDemoArgument)
    }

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

struct DemoRootView: View {
    private static let longUndoWindow: Duration = .seconds(30)
    private static let manyLinks = 200
    // Store screenshots show the real public addresses.
    private static let publicWebURL = URL(string: "https://app.seelater.link")!
    private static let publicConnectorURL = URL(string: "https://app.seelater.link/mcp")!

    @State private var session = SignedInSession.demo(
        todayWiring: AppServices.today,
        undoWindow: Self.has(SeeLaterApp.longUndoArgument)
            ? Self.longUndoWindow
            : LinksModel.defaultUndoWindow,
        linkCount: Self.linkCount,
        tabGrouping: Self.tabGrouping,
        offersCopiedLink: Self.has(SeeLaterApp.copiedLinkArgument),
        offersClaudeOnboarding: Self.has(SeeLaterApp.claudeOnboardingArgument)
    )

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
        if has(SeeLaterApp.noTopicsArgument) {
            return UnavailableTabGrouping()
        }
        if has(SeeLaterApp.standInTopicsArgument) {
            return SampleTabs.groupingModel(delay: standInDelay)
        }
        return OnDeviceTabGrouping()
    }

    private static let standInDelay: Duration = .seconds(2)

    private static var linkCount: Int? {
        if has(SeeLaterApp.emptyArgument) {
            return 0
        }
        return has(SeeLaterApp.manyArgument) ? manyLinks : nil
    }

    var body: some View {
        SignedInView(session: session, router: AppServices.router) {
            AccountView(
                account: account,
                profile: session.accountProfile,
                waitingUploads: 0,
                webURL: Self.publicWebURL,
                connectorURL: Self.publicConnectorURL,
                focus: AppServices.router.accountFocus
            ) {
                ReminderSettingsView(model: AppServices.today.reminder)
                LinkOpeningSection()
            }
        }
        .environment(\.siteIcons, SampleSiteIcons.loader)
        .preferredColorScheme(Self.has(SeeLaterApp.darkArgument) ? .dark : nil)
    }

    private static func has(_ argument: String) -> Bool {
        ProcessInfo.processInfo.arguments.contains(argument)
    }
}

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
                animatesBackground: SeeLaterApp.animatesSignIn,
                isLeaving: isLeaving
            )
        } app: {
            DemoRootView()
        }
    }
}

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
                animatesBackground: SeeLaterApp.animatesSignIn,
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
