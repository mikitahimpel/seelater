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
    @State private var tabBarHeight: CGFloat = 0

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
        .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { tabBarHeight = $0 }
        .onDisappear { tabBarHeight = 0 }
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    var body: some View {
        TabView(selection: $router.screen) {
            Tab("Today", systemImage: "sun.horizon", value: AppRouter.Screen.today) {
                TodayView(
                    model: session.today,
                    detail: { pick in
                        LinkScreen(link: pick.link, model: session.links)
                    },
                    stackDestinations: { stack in
                        AnyView(stack.modifier(LinkStackDestinations(model: session.links)))
                    }
                )
                .environment(\.headerBanner, todayCard)
                .tabBarFollows(tabBar)
            }
            Tab("Inbox", systemImage: "tray", value: AppRouter.Screen.inbox) {
                InboxView(model: session.links)
                    .environment(\.searchFieldTrailing, copiedLinkPaste)
                    .tabBarFollows(tabBar)
            }
            Tab("Open now", systemImage: "macbook.and.iphone", value: AppRouter.Screen.openNow) {
                OpenTabsView(model: session.openTabs)
            }
        }
        .safeAreaBar(edge: .bottom, spacing: 0) {
            if !tabBar.isHidden {
                tabBarBar
            }
        }
        .animation(.smooth(duration: 0.35), value: tabBar.isHidden)
        .tint(.primary)
        .environment(tilt)
        .environment(\.tabBarClearance, tabBarHeight)
        .linkHaptics(session.links)
        .environment(\.showAccount, ShowAccountAction { router.isShowingAccount = true })
        .animation(.smooth, value: session.copiedLink.isOffered)
        .animation(.smooth, value: session.claudeOnboarding.isOffered)
        .sheet(isPresented: $router.isShowingAccount, onDismiss: { router.accountFocus = nil }) {
            accountSheet
        }
        .sheet(isPresented: $router.isShowingAddLink) {
            AddLinkSheet(
                saver: session.saver,
                pasteboard: session.copiedLink.pasteboard,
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
            await session.copiedLink.check()
        }
        .onChange(of: session.copiedLink.outcome) { _, outcome in
            guard outcome == .saved else {
                return
            }
            Task { await session.links.saved() }
        }
        .task(id: router.pendingLink?.id) {
            openPendingLink()
        }
    }

    private var copiedLinkPaste: AnyView? {
        guard session.copiedLink.isOffered else {
            return nil
        }
        return AnyView(CopiedLinkPasteButton(model: session.copiedLink))
    }

    private var todayCard: AnyView? {
        guard session.claudeOnboarding.isOffered else {
            return nil
        }
        return AnyView(
            ClaudeOnboardingCard(
                show: {
                    session.claudeOnboarding.finish()
                    router.showClaudeCard()
                },
                dismiss: { session.claudeOnboarding.finish() }
            )
            .transition(.move(edge: .top).combined(with: .opacity))
        )
    }

    private var accountSheet: some View {
        NavigationStack {
            account()
                .navigationTitle("Account")
                .navigationBarTitleDisplayMode(.inline)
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
