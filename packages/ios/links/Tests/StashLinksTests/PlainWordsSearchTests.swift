import Foundation
import StashAPI
import StashPlatform
import Testing
@testable import StashLinks

private func saved(_ number: Int, _ title: String, daysAgo: Double, device: Device) -> Link {
    Link(
        id: LinkID("link-\(number)"), url: "https://example.com/\(number)", title: title,
        status: .seen, tags: [], sourceDeviceId: device.id,
        createdAt: searchNow.addingTimeInterval(-daysAgo * 86_400)
    )
}

/// Saved on Sunday the 13th, last week (2026-12-07 to 2026-12-13), and on Tuesday the 8th.
private let links = [
    saved(1, "Design systems, last week, on the Mac", daysAgo: 2, device: macbook),
    saved(2, "Design tokens, last week, on the laptop", daysAgo: 3, device: laptop),
    saved(3, "Design history, this week", daysAgo: 0.5, device: macbook),
    saved(4, "Design before that, on the Mac", daysAgo: 20, device: macbook),
    saved(5, "Sourdough", daysAgo: 1, device: phone),
]

private let phrase = "what did I save about design last week on the Mac"
private let design = SearchIntent(topic: "design", period: .lastWeek, device: "Mac")

@MainActor
private func model(
    _ parser: FakeSearchIntentParser,
    timeout: Duration = .seconds(5)
) async -> LinksModel {
    let model = LinksModel(
        service: SampleLinksService(links: links),
        devices: SampleDevicesService(devices: [laptop, macbook, phone]),
        searchParser: parser,
        searchParseTimeout: timeout,
        now: { searchNow },
        calendar: searchCalendar
    )
    await model.reload()
    return model
}

@MainActor
struct PlainWordsSearchTests {
    @Test func aPhraseIsSearchedWithWhatTheModelUnderstood() async {
        let parser = FakeSearchIntentParser(.success(design))
        let model = await model(parser)
        model.query = phrase

        await model.search()

        #expect(model.understood?.chips.map(\.title) == ["design", "last week", "MacBook Pro"])
        #expect(model.searchResults?.map(\.id.rawValue) == ["link-1"])
    }

    @Test func theModelIsToldWhatThePersonHas() async {
        let parser = FakeSearchIntentParser(.success(design))
        let model = await model(parser)
        model.query = phrase

        await model.search()

        let context = await parser.contexts.first
        #expect(context?.deviceNames == ["Work laptop", "MacBook Pro", "iPhone"])
        #expect(context?.now == searchNow)
    }

    @Test func aKeywordSkipsTheModel() async {
        let parser = FakeSearchIntentParser(.success(design))
        let model = await model(parser)
        model.query = "sourdough"

        await model.search()

        #expect(await parser.phrases.isEmpty)
        #expect(model.understood == nil)
        #expect(model.searchResults?.map(\.id.rawValue) == ["link-5"])
    }

    @Test func withoutAModelThePhraseIsSearchedUnchanged() async {
        let parser = FakeSearchIntentParser(.success(design), isAvailable: false)
        let model = await model(parser)
        model.query = "design on the Mac"

        await model.search()

        #expect(await parser.phrases.isEmpty)
        #expect(model.understood == nil)
        #expect(model.searchResults == nil || model.searchResults?.isEmpty == true)
    }

    @Test func aFailedModelLeavesThePlainResults() async {
        let parser = FakeSearchIntentParser(.failure(.failed))
        let model = await model(parser)
        model.query = "Design systems"

        await model.search()

        #expect(model.understood == nil)
        #expect(model.searchResults?.map(\.id.rawValue) == ["link-1"])
    }

    @Test func aSlowModelDoesNotHoldTheSearch() async {
        let parser = FakeSearchIntentParser(.success(design), delay: .seconds(3))
        let model = await model(parser, timeout: .milliseconds(50))
        model.query = "Design systems"

        await model.search()

        #expect(model.understood == nil)
        #expect(model.searchResults?.map(\.id.rawValue) == ["link-1"])
    }

    @Test func removingAChipSearchesAgainWithoutTheModel() async {
        let parser = FakeSearchIntentParser(.success(design))
        let model = await model(parser)
        model.query = phrase
        await model.search()

        await model.removeUnderstood(.period)
        #expect(model.searchResults?.map(\.id.rawValue) == ["link-3", "link-1", "link-4"])

        await model.removeUnderstood(.device)
        await model.removeUnderstood(.topic)
        #expect(model.understood == nil)
        #expect(await parser.phrases.count == 1)
    }

    @Test func aPhraseWithEveryChipRemovedIsNotAskedAboutAgain() async {
        let parser = FakeSearchIntentParser(.success(design))
        let model = await model(parser)
        model.query = phrase
        await model.search()
        await model.removeUnderstood(.topic)
        await model.removeUnderstood(.period)
        await model.removeUnderstood(.device)

        await model.search()

        #expect(model.understood == nil)
        #expect(await parser.phrases.count == 1)
    }

    @Test func aSearchWithoutWordsBrowsesByTheFilters() async {
        let intent = SearchIntent(period: .lastWeek, device: "Mac")
        let parser = FakeSearchIntentParser(.success(intent))
        let model = await model(parser)
        model.query = "what I saved last week on the Mac"

        await model.search()

        #expect(model.understood?.chips.map(\.title) == ["last week", "MacBook Pro"])
        #expect(model.searchResults?.map(\.id.rawValue) == ["link-1"])
    }
}
