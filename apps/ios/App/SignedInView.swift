import StashLinks
import StashOpenTabs
import StashPlatform
import StashUI
import SwiftUI

/// The tabs of the app once signed in. Search is the tab bar's own search button (iOS 26 puts
/// it apart, in glass). The live stream runs while the app is in the foreground.
struct SignedInView<Account: View>: View {
    enum Screen: Hashable {
        case inbox
        case openNow
        case account
        case search
    }

    let session: SignedInSession
    let account: () -> Account

    @Environment(\.scenePhase) private var scenePhase
    @State private var screen = Screen.inbox
    /// The device's lean, for covers to follow while the app is in front.
    @State private var tilt = CoverTilt()
    @State private var deviceTilt = DeviceTilt()

    init(session: SignedInSession, @ViewBuilder account: @escaping () -> Account) {
        self.session = session
        self.account = account
    }

    var body: some View {
        TabView(selection: $screen) {
            Tab("Inbox", systemImage: "tray", value: Screen.inbox) {
                InboxView(model: session.links)
            }
            Tab("Open now", systemImage: "macbook.and.iphone", value: Screen.openNow) {
                OpenTabsView(model: session.openTabs)
            }
            Tab("Account", systemImage: "person.crop.circle", value: Screen.account) {
                account()
            }
            Tab(value: Screen.search, role: .search) {
                SearchView(model: session.links)
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .tint(.primary)
        .linkHaptics(session.links)
        .environment(tilt)
        .task(id: scenePhase) {
            guard scenePhase == .active else {
                return
            }
            await session.runLiveUpdates()
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            followTilt(phase == .active)
        }
    }

    /// The sensors run only while the app is in front.
    private func followTilt(_ follows: Bool) {
        guard follows else {
            deviceTilt.stop()
            return
        }
        let tilt = tilt
        deviceTilt.start { x, y in
            tilt.shift = CGSize(width: x, height: y)
        }
    }
}
