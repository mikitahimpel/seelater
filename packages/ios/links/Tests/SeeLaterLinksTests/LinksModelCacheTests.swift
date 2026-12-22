import Foundation
import SeeLaterAPI
import Testing
@testable import SeeLaterLinks

@MainActor
struct LinksModelCacheTests {
    let links = [
        link(1, .new, minutesAgo: 1, title: "Slow software"),
        link(2, .seen, minutesAgo: 2, title: "Garden cities"),
    ]

    private func temporaryCache() -> ResponseCache {
        ResponseCache(directory: URL.temporaryDirectory.appending(path: UUID().uuidString))
    }

    private func waitForCachedFeed(_ cache: ResponseCache) async -> Bool {
        for _ in 0..<100 {
            if cache.load(LinksPage.self, named: "feed-inbox-all") != nil {
                return true
            }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return false
    }

    @Test func aNewModelShowsTheLastFeedBeforeAnythingLoads() async {
        let cache = temporaryCache()
        let first = LinksModel(service: SampleLinksService(links: links), cache: cache)
        await first.reload()
        #expect(await waitForCachedFeed(cache))

        let second = LinksModel(service: SampleLinksService(links: []), cache: cache)

        #expect(second.feed.links.map(\.id.rawValue) == ["link-1", "link-2"])
        #expect(second.feed.isLoaded)
        #expect(!second.hasReloaded)
    }

    @Test func reloadingReplacesTheCachedFeedAndMarksItFresh() async {
        let cache = temporaryCache()
        let first = LinksModel(service: SampleLinksService(links: links), cache: cache)
        await first.reload()
        #expect(await waitForCachedFeed(cache))

        let second = LinksModel(service: SampleLinksService(links: []), cache: cache)
        await second.reload()

        #expect(second.feed.links.isEmpty)
        #expect(second.hasReloaded)
    }

    @Test func withoutACacheTheFeedStartsUnloaded() {
        let model = LinksModel(service: SampleLinksService(links: links))

        #expect(!model.feed.isLoaded)
        #expect(!model.hasReloaded)
    }
}
