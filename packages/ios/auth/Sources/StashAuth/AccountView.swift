import StashUI
import SwiftUI

/// The Account tab of a signed-in iPhone: that sharing works, how to turn on the Safari
/// extension that reports the phone's tabs, what still waits to upload, and the way to the web
/// app and to sign out. `settings` adds the app's own settings under the messages (the evening
/// reminder), so this package needs to know none of them.
public struct AccountView<Settings: View>: View {
    let account: AccountModel
    let waitingUploads: Int
    let webURL: URL
    let connectorURL: URL?
    /// The section to bring into view when Account opens (from Today's Claude card).
    let focus: AccountSection?
    let settings: Settings

    /// Lets the sheet finish opening before it scrolls.
    private static var scrollDelay: Duration { .milliseconds(450) }

    @State private var confirmsSignOut = false

    public init(
        account: AccountModel,
        waitingUploads: Int,
        webURL: URL,
        connectorURL: URL? = nil,
        focus: AccountSection? = nil,
        @ViewBuilder settings: () -> Settings
    ) {
        self.account = account
        self.waitingUploads = waitingUploads
        self.webURL = webURL
        self.connectorURL = connectorURL
        self.focus = focus
        self.settings = settings()
    }

    public var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 24) {
                    StashMark(subtitle: "This iPhone is connected.")
                    if let connectorURL {
                        UseWithClaudeCard(connectorURL: connectorURL)
                            .id(AccountSection.claude)
                    }
                    StatusMessage(
                        systemImage: "square.and.arrow.up",
                        title: "Share to SeeLater",
                        detail: "Tap Share in any app and pick SeeLater. Saves upload in the "
                            + "background, also after you go offline."
                    )
                    StatusMessage(
                        systemImage: "safari",
                        title: "Your Safari tabs",
                        detail: "Turn on SeeLater in Settings → Apps → Safari → Extensions and "
                            + "allow it on all websites. Open now in SeeLater then lists this "
                            + "iPhone's tabs."
                    )
                    if waitingUploads > 0 {
                        StatusMessage(
                            systemImage: "clock.arrow.circlepath",
                            title: waitingTitle,
                            detail: "They upload as soon as SeeLater can be reached."
                        )
                    }
                    settings
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)
                .padding(.bottom, 96)
            }
            .task(id: focus) {
                guard let focus else {
                    return
                }
                try? await Task.sleep(for: Self.scrollDelay)
                withAnimation(.smooth) {
                    proxy.scrollTo(focus, anchor: .top)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            FloatingGlassBar {
                Link(destination: webURL) {
                    Label("Open SeeLater", systemImage: "safari")
                }
                .buttonStyle(.glass)
                Button(role: .destructive) {
                    confirmsSignOut = true
                } label: {
                    Label("Sign out", systemImage: "rectangle.portrait.and.arrow.right")
                }
                .buttonStyle(.glass)
                .accessibilityIdentifier("sign-out")
            }
        }
        .tint(.primary)
        .sensoryFeedback(.impact(weight: .light), trigger: confirmsSignOut) { _, asking in
            asking
        }
        .confirmationDialog(
            "Sign out of SeeLater on this iPhone?",
            isPresented: $confirmsSignOut,
            titleVisibility: .visible
        ) {
            Button("Sign out", role: .destructive) {
                Task { await account.signOut() }
            }
        } message: {
            Text("Sharing to SeeLater and reporting Safari tabs stop until you sign in again.")
        }
    }

    private var waitingTitle: String {
        waitingUploads == 1 ? "1 save waiting" : "\(waitingUploads) saves waiting"
    }
}

extension AccountView where Settings == EmptyView {
    public init(account: AccountModel, waitingUploads: Int, webURL: URL) {
        self.init(account: account, waitingUploads: waitingUploads, webURL: webURL) {
            EmptyView()
        }
    }
}

/// A part of Account another screen can lead to.
public enum AccountSection: Hashable, Sendable {
    case claude
}
