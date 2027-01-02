import Foundation
import SeeLaterAPI
import SeeLaterAuth
import SeeLaterCapture
import SeeLaterDigest
import SeeLaterLinks
import SeeLaterOpenTabs
import SeeLaterPlatform

@MainActor
final class SignedInSession {
    let tokenID: ApiTokenID?
    let today: TodayModel
    let links: LinksModel
    let openTabs: OpenTabsModel
    let saver: any LinkSaving
    let copiedLink: CopiedLinkCache
    let previewer: any LinkPreviewing
    let claudeOnboarding: ClaudeOnboarding
    let accountProfile: AccountProfileModel
    private let stream: LiveUpdates?

    private init(
        tokenID: ApiTokenID?,
        today: TodayModel,
        links: LinksModel,
        openTabs: OpenTabsModel,
        saver: any LinkSaving,
        pasteboard: any PasteboardLinkDetecting,
        previewer: any LinkPreviewing,
        claudeOnboarding: ClaudeOnboarding,
        accountProfile: AccountProfileModel,
        stream: LiveUpdates?
    ) {
        self.tokenID = tokenID
        self.today = today
        self.links = links
        self.openTabs = openTabs
        self.saver = saver
        self.copiedLink = CopiedLinkCache(pasteboard: pasteboard)
        self.previewer = previewer
        self.claudeOnboarding = claudeOnboarding
        self.accountProfile = accountProfile
        self.stream = stream
    }

    static let cacheFolder = "responses"
    static let keepCacheArgument = "-keep-cache"

    private static var demoCache: ResponseCache {
        guard ProcessInfo.processInfo.arguments.contains(keepCacheArgument) else {
            return .none
        }
        return ResponseCache.inCaches(folder: "demo-\(cacheFolder)", user: "demo")
    }

    static func live(
        tokenID: ApiTokenID,
        apiBaseURL: URL,
        token: @escaping @Sendable () async -> String?,
        todayWiring: TodayWiring,
        saver: any LinkSaving,
        onUnauthorized: @escaping @MainActor () async -> Void
    ) -> SignedInSession {
        let client = SeeLaterClient(baseURL: apiBaseURL, token: token)
        let linksService = SeeLaterLinksService(client: client)
        let cache = ResponseCache.inCaches(folder: cacheFolder, user: tokenID.rawValue)
        let today = TodayModel(
            service: SeeLaterDigestService(client: client),
            cached: todayWiring.cached(),
            onUnauthorized: onUnauthorized,
            onUpdate: { await todayWiring.publish($0) }
        )
        return SignedInSession(
            tokenID: tokenID,
            today: today,
            links: LinksModel(
                service: linksService,
                devices: SeeLaterDevicesService(client: client),
                recentSearches: DefaultsRecentSearchesStore(),
                searchParser: OnDeviceSearchIntentParser(),
                cache: cache,
                onUnauthorized: onUnauthorized
            ),
            openTabs: OpenTabsModel(
                service: SeeLaterOpenTabsService(client: client),
                grouping: OnDeviceTabGrouping(),
                cache: cache,
                onUnauthorized: onUnauthorized
            ),
            saver: saver,
            pasteboard: SystemPasteboard(),
            previewer: WebLinkPreviewer(),
            claudeOnboarding: ClaudeOnboarding(),
            accountProfile: AccountProfileModel(
                loader: SeeLaterAccountProfileLoader(client: client),
                cache: cache
            ),
            stream: LiveUpdates(client: client, service: linksService)
        )
    }

    private static func demoDigest(links: [SeeLaterAPI.Link]) -> SampleDigestService {
        let highlighted = links.filter { ["link-4", "link-2"].contains($0.id.rawValue) }
            .sorted { $0.id.rawValue > $1.id.rawValue }
        return SampleDigestService(
            digest: SampleDigestService.digest(highlighting: highlighted),
            links: links
        )
    }

    static func demo(
        todayWiring: TodayWiring,
        undoWindow: Duration = LinksModel.defaultUndoWindow,
        linkCount: Int? = nil,
        tabGrouping: any TabGrouping = OnDeviceTabGrouping(),
        offersCopiedLink: Bool = false,
        offersClaudeOnboarding: Bool = false
    ) -> SignedInSession {
        let links: [SeeLaterAPI.Link] = switch linkCount {
        case nil:
            SampleDemoLinks.links
        case 0:
            []
        case let count?:
            SampleDemoLinks.many(count)
        }
        let linksModel = LinksModel(
            service: SampleLinksService(links: links, arrivals: SampleDemoLinks.arrivals),
            devices: SampleDevicesService(),
            undoWindow: undoWindow,
            recentSearches: InMemoryRecentSearchesStore(SampleDemoLinks.recentSearches),
            searchParser: demoSearchParser,
            cache: demoCache
        )
        let saver = DemoLinkSaver { url in
            await MainActor.run { linksModel.apply(SampleDemoLinks.saved(url: url)) }
        }
        return SignedInSession(
            tokenID: nil,
            today: TodayModel(
                service: demoDigest(links: links),
                undoWindow: undoWindow,
                onUpdate: { await todayWiring.publish($0) }
            ),
            links: linksModel,
            openTabs: OpenTabsModel(
                service: SampleOpenTabsService(),
                grouping: tabGrouping,
                undoWindow: undoWindow,
                defaults: UserDefaults(suiteName: "demo-\(UUID().uuidString)") ?? .standard,
                cache: demoCache
            ),
            saver: saver,
            pasteboard: FakePasteboard(holdsLink: offersCopiedLink),
            previewer: demoPreviewer,
            claudeOnboarding: demoOnboarding(offered: offersClaudeOnboarding),
            accountProfile: AccountProfileModel(
                loader: SampleAccountProfileLoader(),
                cache: demoCache
            ),
            stream: nil
        )
    }

    private static var demoPreviewer: any LinkPreviewing {
        let picture = Bundle.main.url(
            forResource: "notebook", withExtension: "jpg", subdirectory: "DemoPictures"
        )
        let page = URL(string: "https://example.com")!
        let video = URL(string: "https://video.example.org")!
        let frame = Bundle.main.url(
            forResource: "garden-cities", withExtension: "jpg", subdirectory: "DemoPictures"
        )
        return SampleLinkPreviewer(
            previews: [
                LinkPreview(url: page, title: "Why a paper notebook still wins", imageURL: picture),
                LinkPreview(
                    url: video, title: "Garden cities, a hundred years on", imageURL: frame,
                    isVideo: true
                ),
            ],
            delay: .milliseconds(600)
        )
    }

    private static func demoOnboarding(offered: Bool) -> ClaudeOnboarding {
        let defaults = UserDefaults(suiteName: "demo-claude-\(UUID().uuidString)") ?? .standard
        let onboarding = ClaudeOnboarding(defaults: defaults)
        if !offered {
            onboarding.finish()
        }
        return onboarding
    }

    private static var demoSearchParser: any SearchIntentParsing {
        if ProcessInfo.processInfo.arguments.contains(AppServices.realSearchModelArgument) {
            return OnDeviceSearchIntentParser()
        }
        let reading = SearchIntent(topic: "software", period: .pastWeek, device: "laptop")
        return FakeSearchIntentParser(.success(reading))
    }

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
            openTabs.apply(event)
        case .reconnected:
            Task { await openTabs.reload() }
        case .caughtUp(let changed):
            for link in changed {
                links.apply(link)
            }
        }
    }
}

private struct DemoLinkSaver: LinkSaving {
    static let failingHost = "fail.example.com"

    let onSave: @Sendable (URL) async -> Void

    func save(url: URL, title: String?) async throws(CaptureError) -> CaptureReceipt {
        guard url.host() != Self.failingHost else {
            throw .storage("The link could not be stored on this iPhone.")
        }
        await onSave(url)
        return .uploading
    }
}
