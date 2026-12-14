import StashAuth
import StashLinks
import StashPlatform
import SwiftUI

@main
struct StashApp: App {
    /// The launch argument that starts the app on invented links and tabs, signed in and with no
    /// server: for simulator screenshots and the UI tests (`-demo`).
    static let demoArgument = "-demo"
    /// With `-demo`: dark mode whatever the simulator's setting, for the UI tests' dark
    /// screenshots (setting the simulator's appearance from a test does not reach the app).
    static let darkArgument = "-dark"
    /// With `-demo`: Undo stays 30 seconds, so a UI test on a slow simulator can still reach it.
    static let longUndoArgument = "-long-undo"
    /// With `-demo`: 200 links in the Inbox, to check that a long list scrolls smoothly.
    static let manyArgument = "-many"
    /// With `-demo`: an empty Inbox, for its well.
    static let emptyArgument = "-empty"

    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel.make()

    init() {
        // The lists draw their own well for pull to refresh.
        SystemRefreshIndicator.hide()
    }

    private var isDemo: Bool {
        ProcessInfo.processInfo.arguments.contains(Self.demoArgument)
    }

    var body: some Scene {
        WindowGroup {
            if isDemo {
                DemoRootView()
            } else {
                appRoot
            }
        }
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

/// The signed-in screens on the demo session. Its Account tab only says what this launch is.
struct DemoRootView: View {
    /// How long Undo stays with `-long-undo`.
    private static let longUndoWindow: Duration = .seconds(30)
    /// How many links `-many` shows.
    private static let manyLinks = 200

    @State private var session = SignedInSession.demo(
        undoWindow: Self.has(StashApp.longUndoArgument)
            ? Self.longUndoWindow
            : LinksModel.defaultUndoWindow,
        linkCount: Self.linkCount
    )

    private static var linkCount: Int? {
        if has(StashApp.emptyArgument) {
            return 0
        }
        return has(StashApp.manyArgument) ? manyLinks : nil
    }

    var body: some View {
        SignedInView(session: session) {
            ContentUnavailableView(
                "Demo",
                systemImage: "person.crop.circle",
                description: Text("Invented links and tabs. Launch without -demo to sign in.")
            )
        }
        .preferredColorScheme(Self.has(StashApp.darkArgument) ? .dark : nil)
    }

    private static func has(_ argument: String) -> Bool {
        ProcessInfo.processInfo.arguments.contains(argument)
    }
}

/// Sign-in until this iPhone has a device token, then the Inbox, Open now, Account and search.
struct RootView: View {
    let model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if model.account.isSignedIn, let session = model.session {
                SignedInView(session: session) {
                    AccountView(
                        account: model.account,
                        waitingUploads: model.waitingUploads,
                        webURL: model.configuration.webURL
                    )
                }
            } else if model.account.isSignedIn {
                ProgressView()
            } else {
                SignInView(
                    account: model.account,
                    deviceName: DeviceInfo.defaultName,
                    webURL: model.configuration.webURL
                )
            }
        }
        .animation(.default, value: model.account.isSignedIn)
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
}
