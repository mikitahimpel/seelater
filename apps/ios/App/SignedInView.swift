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
    @State private var addTaps = 0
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
                Color.clear
            } label: {
                Label("Add", systemImage: "plus")
            }
        }
        // Minimizing on scroll brought the bar back only at the top of a list.
        .tabBarMinimizeBehavior(.never)
        .tint(.primary)
        .environment(tilt)
        .linkHaptics(session.links)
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

    private var copiedLinkCard: AnyView? {
        guard session.copiedLink.isOffered else {
            return nil
        }
        return AnyView(
            CopiedLinkBanner(model: session.copiedLink)
                .transition(.move(edge: .top).combined(with: .opacity))
        )
    }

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
