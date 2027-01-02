import SeeLaterAuth
import SeeLaterCapture
import SeeLaterDigest
import SeeLaterLinks
import SeeLaterOpenTabs
import SeeLaterPlatform
import SeeLaterUI
import SwiftUI

struct SignedInView<Account: View>: View {
    let session: SignedInSession
    @Bindable var router: AppRouter
    let account: () -> Account

    @Environment(\.scenePhase) private var scenePhase
    @State private var tilt = CoverTilt()
    @State private var deviceTilt = DeviceTilt()
    @Environment(\.openURL) private var openURL
    @State private var tabBar = TabBarVisibility()
    @State private var tabBarRoom: CGFloat = 0

    init(
        session: SignedInSession,
        router: AppRouter,
        @ViewBuilder account: @escaping () -> Account
    ) {
        self.session = session
        self.router = router
        self.account = account
    }

    private var tabItems: [SeeLaterTabBarItem<AppRouter.Screen>] {
        [
            SeeLaterTabBarItem(id: .today, title: "Today", systemImage: "sun.horizon"),
            SeeLaterTabBarItem(id: .inbox, title: "Inbox", systemImage: "tray"),
            SeeLaterTabBarItem(id: .openNow, title: "Open now", systemImage: "macbook.and.iphone"),
        ]
    }

    private var tabBarBar: some View {
        SeeLaterTabBar(
            items: tabItems,
            selection: $router.screen,
            addLabel: "Add a link",
            add: { router.isShowingAddLink = true }
        )
        .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { tabBarRoom = $0 }
    }

    var body: some View {
        TabView(selection: $router.screen) {
            Tab("Today", systemImage: "sun.horizon", value: AppRouter.Screen.today) {
                TodayView(
                    model: session.today,
                    detail: { pick in
                        LinkScreen(link: pick.link, model: session.links)
                    },
                    destinations: LinkStackDestinations(model: session.links)
                ) {
                    todayCard
                }
                .tabBarFollows(tabBar)
            }
            Tab("Inbox", systemImage: "tray", value: AppRouter.Screen.inbox) {
                InboxView(model: session.links)
                    .tabBarFollows(tabBar)
            }
            Tab("Open now", systemImage: "macbook.and.iphone", value: AppRouter.Screen.openNow) {
                OpenTabsView(model: session.openTabs)
                    .tabBarFollows(tabBar)
            }
        }
        .overlay(alignment: .bottom) {
            FloatingTabBar(visibility: tabBar) {
                tabBarBar
            }
        }
        .tint(.primary)
        .environment(tilt)
        .environment(\.tabBarRoom, tabBarRoom)
        .linkHaptics(session.links)
        .environment(\.showAccount, ShowAccountAction { router.isShowingAccount = true })
        .animation(.smooth, value: session.claudeOnboarding.isOffered)
        .sheet(isPresented: $router.isShowingAccount, onDismiss: { router.accountFocus = nil }) {
            accountSheet
        }
        .sheet(isPresented: $router.isShowingAddLink) {
            AddLinkSheet(
                saver: session.saver,
                copiedLink: session.copiedLink,
                previewer: session.previewer,
                close: { router.isShowingAddLink = false }
            )
        }
        .onDisappear {
            router.showToday()
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else {
                return
            }
            await session.runLiveUpdates()
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            followTilt(phase == .active)
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else {
                return
            }
            await session.copiedLink.refresh()
        }
        .task(id: router.pendingLink?.id) {
            openPendingLink()
        }
    }

    @ViewBuilder private var todayCard: some View {
        if session.claudeOnboarding.isOffered {
            ClaudeOnboardingCard(
                show: {
                    session.claudeOnboarding.finish()
                    router.showClaudeCard()
                },
                dismiss: { session.claudeOnboarding.finish() }
            )
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }

    private var accountSheet: some View {
        NavigationStack {
            account()
                .navigationTitle("Account")
                .navigationBarTitleDisplayMode(.inline)
                .scrollEdgeEffectStyle(.soft, for: .top)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close", systemImage: "xmark", role: .close) {
                            router.isShowingAccount = false
                        }
                        .accessibilityIdentifier("account-done")
                    }
                }
        }
        .tint(.primary)
    }

    private func openPendingLink() {
        guard let link = router.takePendingLink() else {
            return
        }
        openURL(link.url)
        Task { await session.today.markOpened(id: link.id) }
    }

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

/// The tab bar floats over the tab view and only this view watches whether it is hidden, so a
/// push or pop animates the bar alone: no tab's layout or body depends on it (`tabBarRoom()`).
/// It stays built while hidden and only slides and fades: building the glass bar again on every
/// pop would be main-thread work inside the transition.
private struct FloatingTabBar<Bar: View>: View {
    private static var hiddenDrop: CGFloat { 24 }

    let visibility: TabBarVisibility
    @ViewBuilder let bar: Bar

    var body: some View {
        let isHidden = visibility.isHidden
        bar
            .offset(y: isHidden ? Self.hiddenDrop : 0)
            .opacity(isHidden ? 0 : 1)
            .allowsHitTesting(!isHidden)
            .accessibilityHidden(isHidden)
            .animation(.smooth(duration: 0.35), value: isHidden)
    }
}
