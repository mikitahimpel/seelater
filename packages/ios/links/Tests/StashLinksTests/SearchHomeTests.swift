import Foundation
import StashAPI
import Testing
@testable import StashLinks

private let base = Date(timeIntervalSince1970: 1_800_000_000)
private let day: Double = 24 * 60 * 60

private func tagged(
    _ number: Int,
    _ status: LinkStatus = .seen,
    daysAgo: Double = 0,
    tags: [String] = []
) -> Link {
    Link(
        id: LinkID("link-\(number)"),
        url: "https://example.com/\(number)",
        title: "Link \(number)",
        status: status,
        tags: tags,
        createdAt: base.addingTimeInterval(-daysAgo * day)
    )
}

struct RecentSearchesTests {
    @Test func theNewestTermComesFirstAndARepeatMovesUp() {
        var searches = RecentSearches()
        searches.add("garden")
        searches.add("moss")
        searches.add("  Garden ")

        #expect(searches.terms == ["Garden", "moss"])
    }

    @Test func onlyTheLastSixStay() {
        var searches = RecentSearches()
        for number in 1...8 {
            searches.add("term \(number)")
        }

        #expect(searches.terms.count == RecentSearches.limit)
        #expect(searches.terms.first == "term 8")
        #expect(searches.terms.last == "term 3")
    }

    @Test func blankTextIsNotASearch() {
        var searches = RecentSearches()
        searches.add("   ")

        #expect(searches.terms.isEmpty)
    }

    @Test func clearingEmptiesThem() {
        var searches = RecentSearches(terms: ["a", "b"])
        searches.clear()

        #expect(searches.terms.isEmpty)
    }
}

struct SearchSuggestionsTests {
    @Test func tagsComeByHowManyLinksCarryThem() {
        let links = [
            tagged(1, tags: ["tools", "Essays"]),
            tagged(2, tags: ["essays"]),
            tagged(3, tags: ["cities"]),
        ]
        let suggestions = SearchSuggestions(links: links, now: base)

        #expect(suggestions.tags == ["Essays", "cities", "tools"])
    }

    @Test func recentlySavedKeepsTheNewestEight() {
        let links = (1...12).map { tagged($0, daysAgo: Double($0) / 100) }
        let suggestions = SearchSuggestions(links: links, now: base)

        #expect(suggestions.recentlySaved.count == SearchSuggestions.recentLimit)
        #expect(suggestions.recentlySaved.first?.id.rawValue == "link-1")
    }

    /// Eight fresh saves fill Recently saved; what is older can be rediscovered.
    private let fresh = (1...8).map { tagged(100 + $0, .seen, daysAgo: Double($0) / 100) }

    @Test func rediscoverPicksTheOldestLinksNeverOpened() {
        let older = [
            tagged(4, .new, daysAgo: 9),
            tagged(5, .new, daysAgo: 1),
            tagged(3, .new, daysAgo: 20),
            tagged(2, .seen, daysAgo: 30),
        ]
        let suggestions = SearchSuggestions(links: fresh + older, now: base)

        #expect(suggestions.rediscover.map(\.id.rawValue) == ["link-3", "link-4"])
    }

    @Test func aLinkAlreadyUnderRecentlySavedIsNotRediscovered() {
        let links = (1...3).map { tagged($0, .new, daysAgo: 10 + Double($0)) }
        let suggestions = SearchSuggestions(links: links, now: base)

        #expect(suggestions.rediscover.isEmpty)
    }

    @Test func noLinksOffersNothing() {
        #expect(SearchSuggestions(links: [], now: base).isEmpty)
    }
}

@MainActor
struct RecentSearchesModelTests {
    @Test func theModelRemembersSearchesInItsStore() {
        let store = InMemoryRecentSearchesStore(["old"])
        let model = LinksModel(service: SampleLinksService(links: []), recentSearches: store)
        model.rememberSearch("garden")

        #expect(model.recentSearches.terms == ["garden", "old"])
        #expect(store.load().terms == ["garden", "old"])

        model.clearRecentSearches()
        #expect(store.load().terms.isEmpty)
    }
}
