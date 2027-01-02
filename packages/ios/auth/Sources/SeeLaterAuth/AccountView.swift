import SeeLaterAPI
import SeeLaterPlatform
import SeeLaterUI
import SwiftUI

public struct AccountView<Settings: View>: View {
    let account: AccountModel
    let profile: AccountProfileModel
    let waitingUploads: Int
    let webURL: URL
    let connectorURL: URL?
    let focus: AccountSection?
    let settings: Settings

    private static var scrollDelay: Duration { .milliseconds(450) }
    private static var avatarSide: CGFloat { 72 }

    @Environment(\.openURL) private var openURL
    @State private var confirmsSignOut = false
    @State private var showsClaudeSteps = false

    public init(
        account: AccountModel,
        profile: AccountProfileModel,
        waitingUploads: Int,
        webURL: URL,
        connectorURL: URL? = nil,
        focus: AccountSection? = nil,
        @ViewBuilder settings: () -> Settings
    ) {
        self.account = account
        self.profile = profile
        self.waitingUploads = waitingUploads
        self.webURL = webURL
        self.connectorURL = connectorURL
        self.focus = focus
        self.settings = settings()
    }

    public var body: some View {
        ScrollViewReader { proxy in
            List {
                person
                if let connectorURL {
                    claude(connectorURL)
                }
                devices
                settings
                sharing
                about
                signOut
            }
            #if os(iOS)
            .listStyle(.insetGrouped)
            #endif
            .task(id: focus) {
                guard let focus else {
                    return
                }
                showsClaudeSteps = focus == .claude
                try? await Task.sleep(for: Self.scrollDelay)
                withAnimation(.smooth) {
                    proxy.scrollTo(focus, anchor: .top)
                }
            }
        }
        .skeletonHandoff(value: showsPlaceholder)
        .task {
            await profile.load()
        }
        .tint(.primary)
        .sensoryFeedback(.impact(weight: .light), trigger: confirmsSignOut) { _, asking in
            asking
        }
        .sensoryFeedback(.selection, trigger: showsClaudeSteps)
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

    private var showsPlaceholder: Bool {
        profile.profile == nil && !profile.hasLoaded
    }

    private var person: some View {
        Section {
            VStack(spacing: 12) {
                avatar
                VStack(spacing: 2) {
                    if showsPlaceholder {
                        SkeletonLine(.cardTitle, width: 0.46, alignment: .center)
                            .skeleton()
                    } else {
                        Text(profile.profile?.name ?? "Your account")
                            .font(.title2.bold())
                            .accessibilityIdentifier("account-name")
                    }
                    Text("Signed in on this iPhone")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
            .accessibilityElement(children: .combine)
        }
    }

    private var avatar: some View {
        ZStack {
            if showsPlaceholder {
                Circle()
                    .fill(SkeletonMetrics.fill)
                    .skeleton()
            } else {
                Circle()
                    .fill(.fill.tertiary)
                if let initials = profile.profile?.initials {
                    Text(initials)
                        .font(.title.weight(.semibold))
                } else {
                    Image(systemName: "person.fill")
                        .font(.title)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: Self.avatarSide, height: Self.avatarSide)
        .accessibilityHidden(true)
    }

    private func claude(_ connectorURL: URL) -> some View {
        Section {
            claudeHeader
                .id(AccountSection.claude)
            if showsClaudeSteps {
                UseWithClaudeCard(connectorURL: connectorURL, isEmbedded: true)
            }
        }
    }

    /// Not a DisclosureGroup: its rows are indented past the label's icon, off the card's grid.
    private var claudeHeader: some View {
        Button {
            withAnimation(.snappy) {
                showsClaudeSteps.toggle()
            }
        } label: {
            HStack(spacing: 12) {
                AppMark(size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Use with Claude")
                        .font(.headline)
                    Text("Ask Claude about your links.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .rotationEffect(.degrees(showsClaudeSteps ? 90 : 0))
            }
            .contentShape(.rect)
        }
        .alignmentGuide(.listRowSeparatorLeading) { dimensions in
            dimensions[.leading]
        }
        .accessibilityValue(showsClaudeSteps ? "Expanded" : "Collapsed")
        .accessibilityIdentifier("use-with-claude-row")
    }

    @ViewBuilder private var devices: some View {
        if let list = profile.profile?.devices, !list.isEmpty {
            Section("Devices") {
                ForEach(list, id: \.id) { device in
                    deviceRow(device)
                }
                chromeRow
            }
            .accessibilityIdentifier("account-devices")
        } else if showsPlaceholder {
            Section("Devices") {
                ForEach(0..<2, id: \.self) { index in
                    HStack(spacing: 16) {
                        SkeletonTile(radius: 8)
                            .frame(width: 28, height: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            SkeletonLine(.body, width: SkeletonWidths.title(index + 3))
                            SkeletonLine(.summary, width: SkeletonWidths.meta(index))
                        }
                    }
                    .skeleton()
                }
            }
        }
    }

    /// The extension doesn't run in Chrome yet; the row says it is on the way.
    private var chromeRow: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text("Chrome")
                Text("Coming soon")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: "globe")
                .frame(width: 28)
        }
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("account-chrome-coming-soon")
    }

    private func deviceRow(_ device: Device) -> some View {
        let isThisDevice = device.id == account.credentials?.deviceID
        return Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(device.name)
                Text(device.accountDetail(isThisDevice: isThisDevice))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: device.accountSymbol)
                .frame(width: 28)
        }
    }

    private var sharing: some View {
        Section("Share and Safari") {
            if waitingUploads > 0 {
                helpRow(
                    systemImage: "clock.arrow.circlepath",
                    title: waitingUploads == 1 ? "1 save waiting" : "\(waitingUploads) saves waiting",
                    detail: "They upload as soon as SeeLater can be reached."
                )
            }
            helpRow(
                systemImage: "square.and.arrow.up",
                title: "Share to SeeLater",
                detail: "Tap Share in any app and pick SeeLater. Saves upload in the background, "
                    + "also after you go offline."
            )
            VStack(alignment: .leading, spacing: 10) {
                helpRow(
                    systemImage: "safari",
                    title: "Safari extension",
                    detail: "Turn on SeeLater in Settings → Apps → Safari → Extensions and allow it "
                        + "on all websites. Open now then lists this iPhone's tabs."
                )
                if let settingsURL = SystemSettings.appURL {
                    Button("Open Settings") {
                        openURL(settingsURL)
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
                    .padding(.leading, 40)
                }
            }
        }
    }

    private func helpRow(systemImage: String, title: String, detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: systemImage)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var about: some View {
        Section("About") {
            LabeledContent("Version", value: Self.info("CFBundleShortVersionString"))
            LabeledContent("Build", value: Self.info("CFBundleVersion"))
            Link(destination: webURL) {
                Label("Open SeeLater on the web", systemImage: "safari")
            }
            .accessibilityIdentifier("open-web")
        }
    }

    private var signOut: some View {
        Section {
            Button(role: .destructive) {
                confirmsSignOut = true
            } label: {
                Label("Sign out", systemImage: "rectangle.portrait.and.arrow.right")
            }
            .accessibilityIdentifier("sign-out")
        }
    }

    private static func info(_ key: String) -> String {
        Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "–"
    }
}

public enum AccountSection: Hashable, Sendable {
    case claude
}

#Preview("Account") {
    let account = AccountModel(
        flow: SignInFlow(
            apiBaseURL: URL(string: "https://example.com/api")!,
            relyingPartyID: "example.com",
            credentials: CredentialStore(secrets: InMemorySecretStore())
        ),
        store: CredentialStore(secrets: InMemorySecretStore()),
        apiBaseURL: URL(string: "https://example.com/api")!
    )
    NavigationStack {
        AccountView(
            account: account,
            profile: AccountProfileModel(loader: SampleAccountProfileLoader()),
            waitingUploads: 0,
            webURL: URL(string: "https://example.com")!,
            connectorURL: URL(string: "https://example.com/mcp")!
        ) {}
        .navigationTitle("Account")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}
