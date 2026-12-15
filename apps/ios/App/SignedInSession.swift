import Foundation
import StashAPI
import StashDigest
import StashLinks
import StashOpenTabs
import StashPlatform

/// The screens' models of one signed-in account, and the live stream that keeps them current.
/// A new sign-in gets a new session, so nothing of the previous account stays on screen.
@MainActor
final class SignedInSession {
    let tokenID: ApiTokenID?
    let today: TodayModel
    let links: LinksModel
    let openTabs: OpenTabsModel
    /// `nil` in the demo launch, which has no server to stream from.
    private let stream: LiveUpdates?

    private init(
        tokenID: ApiTokenID?,
        today: TodayModel,
        links: LinksModel,
        openTabs: OpenTabsModel,
        stream: LiveUpdates?
    ) {
        self.tokenID = tokenID
        self.today = today
        self.links = links
        self.openTabs = openTabs
        self.stream = stream
    }

    /// The live session: every request reads the device token from the Keychain when it is sent.
    /// A 401 on any screen asks `onUnauthorized` to check the token, which signs out if it is gone.
    static func live(
        tokenID: ApiTokenID,
        apiBaseURL: URL,
        token: @escaping @Sendable () async -> String?,
        todayWiring: TodayWiring,
        onUnauthorized: @escaping @MainActor () async -> Void
    ) -> SignedInSession {
        let client = StashClient(baseURL: apiBaseURL, token: token)
        let linksService = StashLinksService(client: client)
        let today = TodayModel(
            service: StashDigestService(client: client),
            cached: todayWiring.cached(),
            onUnauthorized: onUnauthorized,
            onUpdate: { await todayWiring.publish($0) }
        )
        return SignedInSession(
            tokenID: tokenID,
            today: today,
            links: LinksModel(
                service: linksService,
                devices: StashDevicesService(client: client),
                recentSearches: DefaultsRecentSearchesStore(),
                searchParser: OnDeviceSearchIntentParser(),
                onUnauthorized: onUnauthorized
            ),
            openTabs: OpenTabsModel(
                service: StashOpenTabsService(client: client),
                grouping: OnDeviceTabGrouping(),
                onUnauthorized: onUnauthorized
            ),
            stream: LiveUpdates(client: client, service: linksService)
        )
    }

    /// Today's demo picks come from the Inbox's sample links, so a pick opens the same link's
    /// screen: the digest highlights the sourdough schedule and the garden cities.
    private static func demoDigest(links: [StashAPI.Link]) -> SampleDigestService {
        let highlighted = links.filter { ["link-4", "link-2"].contains($0.id.rawValue) }
            .sorted { $0.id.rawValue > $1.id.rawValue }
        return SampleDigestService(
            digest: SampleDigestService.digest(highlighting: highlighted),
            links: links
        )
    }

    /// Invented links and tabs, no server: for simulator screenshots and UI tests. `linkCount`
    /// fills the Inbox up to that many links, for scrolling a long list; 0 leaves it empty.
    /// Today's snapshot still goes to the App Group, so the widget shows the samples.
    static func demo(
        todayWiring: TodayWiring,
        undoWindow: Duration = LinksModel.defaultUndoWindow,
        linkCount: Int? = nil,
        tabGrouping: any TabGrouping = OnDeviceTabGrouping()
    ) -> SignedInSession {
        let links: [StashAPI.Link] = switch linkCount {
        case nil:
            SampleDemoLinks.links
        case 0:
            []
        case let count?:
            SampleDemoLinks.many(count)
        }
        return SignedInSession(
            tokenID: nil,
            today: TodayModel(
                service: demoDigest(links: links),
                onUpdate: { await todayWiring.publish($0) }
            ),
            links: LinksModel(
                service: SampleLinksService(links: links, arrivals: SampleDemoLinks.arrivals),
                devices: SampleDevicesService(),
                undoWindow: undoWindow,
                recentSearches: InMemoryRecentSearchesStore(SampleDemoLinks.recentSearches),
                searchParser: demoSearchParser
            ),
            openTabs: OpenTabsModel(
                service: SampleOpenTabsService(),
                grouping: tabGrouping,
                undoWindow: undoWindow,
                // Not the person's own choice: the demo always starts grouped by device.
                defaults: UserDefaults(suiteName: "demo-\(UUID().uuidString)") ?? .standard
            ),
            stream: nil
        )
    }

    /// The demo's reading of a phrase in plain words: always the same, so a UI test does not
    /// depend on a model, unless the launch asks for the real one.
    private static var demoSearchParser: any SearchIntentParsing {
        if ProcessInfo.processInfo.arguments.contains(AppServices.realSearchModelArgument) {
            return OnDeviceSearchIntentParser()
        }
        let reading = SearchIntent(topic: "software", period: .pastWeek, device: "laptop")
        return FakeSearchIntentParser(.success(reading))
    }

    /// Holds the live stream open until the calling task is cancelled (the app leaves the
    /// foreground), and lays every change over the screens.
    func runLiveUpdates() async {
        guard let stream else {
            return
        }
        await stream.run { change in
            self.route(change)
        }
    }

    private func route(_ change: LiveChange) {
        switch change {
        case .event(let event):
            links.apply(event)
            // Today is a few picks, not a feed: the next load or pull to refresh brings changes.
            openTabs.apply(event)
        case .reconnected:
            // Tabs have no catch-up by time: Open now asks for all of them again.
            Task { await openTabs.reload() }
        case .caughtUp(let changed):
            for link in changed {
                links.apply(link)
            }
        }
    }
}
