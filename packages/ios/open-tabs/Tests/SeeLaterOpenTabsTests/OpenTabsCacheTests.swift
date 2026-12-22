import Foundation
import SeeLaterAPI
import Testing
@testable import SeeLaterOpenTabs

@MainActor
struct OpenTabsCacheTests {
    private func temporaryCache() -> ResponseCache {
        ResponseCache(directory: URL.temporaryDirectory.appending(path: UUID().uuidString))
    }

    private func defaults() -> UserDefaults {
        UserDefaults(suiteName: "tabs-cache-\(UUID().uuidString)") ?? .standard
    }

    private func waitForCache(_ cache: ResponseCache) async -> Bool {
        for _ in 0..<100 {
            let board = cache.load(AllTabs.self, named: "open-tabs")
            let topics = cache.load([String: String].self, named: "open-tabs-topics")
            if board != nil, topics != nil {
                return true
            }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return false
    }

    @Test func aNewModelShowsTheLastBoardAndItsTopicsBeforeAnythingLoads() async {
        let cache = temporaryCache()
        let first = OpenTabsModel(
            service: SampleOpenTabsService(),
            grouping: SampleTabs.groupingModel(),
            defaults: defaults(),
            cache: cache
        )
        await first.reload()
        await first.waitForNaming()
        #expect(await waitForCache(cache))

        let second = OpenTabsModel(
            service: SampleOpenTabsService(),
            grouping: SampleTabs.groupingModel(),
            defaults: defaults(),
            cache: cache
        )

        #expect(!second.board.sections.isEmpty)
        #expect(second.board.isLoaded)
        #expect(second.isTopical)
        #expect(!second.hasReloaded)
    }

    @Test func reloadingMarksTheBoardFresh() async {
        let model = OpenTabsModel(service: SampleOpenTabsService(), defaults: defaults())
        #expect(!model.hasReloaded)

        await model.reload()

        #expect(model.hasReloaded)
    }
}
