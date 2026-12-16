import StashAuth
import StashCapture
import StashDigest
import StashLinks
import StashOpenTabs
import StashPlatform
import StashUI
import SwiftUI

/// The tabs of the app once signed in: Today, the Inbox and Open now, and "+" Add, which iOS 26
/// sets apart in its own glass circle (the tab bar's `.search` role, with a plus). Add is never a
/// place to be: a tap opens the "Add a link" sheet over the tab that was open. Search is the
/// Inbox's field. Account is a sheet from the person button of Today and the Inbox. The live stream runs while the app is in the foreground.
/// The router switches tabs for the evening reminder and the widget, and hands over the link a
/// widget row asked to open.
struct SignedInView<Account: View>: View {
    let session: SignedInSession
    @Bindable var router: AppRouter
    let account: () -> Account

    @Environment(\.scenePhase) private var scenePhase
    /// The device's lean, for covers to follow while the app is in front.
    @State private var tilt = CoverTilt()
    @State private var deviceTilt = DeviceTilt()
    @Environment(\.openURL) private var openURL
    /// Counts taps on Add, for its haptic: the selection tick is for tabs that change.
    @State private var addTaps = 0
    /// Whether a stack has a link's page open, which has no tab bar of its own to share with.
    @State private var tabBar = TabBarVisibility()

    init(
        session: SignedInSession,
        router: AppRouter,
        @ViewBuilder account: @escaping () -> Account
    ) {
        self.session = session
        self.router = router
        self.account = account
    }

    /// The router's tab. A tap on Add is answered with the sheet and the selection stays where it
    /// was, so the tab bar never lands on an empty page.
    private var tabSelection: Binding<AppRouter.Screen> {
        Binding(
            get: { router.screen },
            set: { screen in
                guard screen != .add else {
                    addTaps += 1
                    router.isShowingAddLink = true
                    return
                }
                router.screen = screen
            }
        )
    }

    var body: some View {
        TabView(selection: tabSelection) {
            Tab("Today", systemImage: "sun.horizon", value: AppRouter.Screen.today) {
                TodayView(
                    model: session.today,
                    detail: { pick in
                        LinkScreen(link: pick.link, model: session.links)
                    },
                    // A link's screen links to others (More like this): Today's stack opens them.
                    stackDestinations: { stack in
                        AnyView(stack.modifier(LinkStackDestinations(model: session.links)))
                    }
                )
                .environment(\.headerBanner, todayCard)
                .tabBarFollows(tabBar)
            }
            Tab("Inbox", systemImage: "tray", value: AppRouter.Screen.inbox) {
                InboxView(model: session.links)
                    .environment(\.headerBanner, copiedLinkCard)
                    .tabBarFollows(tabBar)
            }
            Tab("Open now", systemImage: "macbook.and.iphone", value: AppRouter.Screen.openNow) {
                OpenTabsView(model: session.openTabs)
            }
            Tab(value: AppRouter.Screen.add, role: .search) {
                // Never shown: the selection stays on the tab that was open.
                Color.clear
            } label: {
                Label("Add", systemImage: "plus")
            }
        }
        // The tab bar stays whole: minimized on scroll, it came back only at the very top of a
        // list, which reads as the bar being lost.
        .tabBarMinimizeBehavior(.never)
        .tint(.primary)
        .environment(tilt)
        .linkHaptics(session.links)
        // One tick when the tab changes, whether by a tap or by a link that asks for a screen.
        .sensoryFeedback(.selection, trigger: router.screen)
        .sensoryFeedback(.impact(weight: .light), trigger: addTaps)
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
            // Signing out from the sheet ends these screens; the next sign-in starts on Today.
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
        .task(id: router.pendingLink?.id) {
            openPendingLink()
        }
    }

    /// The banner for a copied link, in the header of Today and the Inbox.
    private var copiedLinkCard: AnyView? {
        guard session.copiedLink.isOffered else {
            return nil
        }
        return AnyView(
            CopiedLinkBanner(model: session.copiedLink)
                .transition(.move(edge: .top).combined(with: .opacity))
        )
    }

    /// Today's card: a copied link comes first, then the one-time "Ask Claude" card.
    private var todayCard: AnyView? {
        if let copied = copiedLinkCard {
            return copied
        }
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

    /// Account over the tabs, with the system's glass close button at the top.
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

    /// A widget row's link: open it in the browser, and make it seen as a tap in Today would.
    private func openPendingLink() {
        guard let link = router.takePendingLink() else {
            return
        }
        openURL(link.url)
        Task { await session.today.markOpened(id: link.id) }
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
