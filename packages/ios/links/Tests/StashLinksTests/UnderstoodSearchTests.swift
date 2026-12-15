import Foundation
import StashAPI
import StashPlatform
import Testing
@testable import StashLinks

/// Tuesday 2026-12-15, noon UTC; weeks start on Monday.
let searchNow = Date(timeIntervalSince1970: 1_797_336_000)

var searchCalendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    calendar.firstWeekday = 2
    return calendar
}

let laptop = Device(
    id: DeviceID("device-laptop"), name: "Work laptop", kind: .zen, mode: .control,
    createdAt: searchNow
)
let macbook = Device(
    id: DeviceID("device-mac"), name: "MacBook Pro", kind: .macAgent, mode: .view,
    createdAt: searchNow
)
let phone = Device(
    id: DeviceID("device-phone"), name: "iPhone", kind: .ios, mode: .view, createdAt: searchNow
)

let searchContext = UnderstoodSearch.Context(
    devices: [laptop, macbook, phone],
    spaces: [SpaceSummary(name: "Reading", color: .blue, linkCount: 3)],
    tags: ["design", "cooking"],
    now: searchNow,
    calendar: searchCalendar
)

private func understand(_ phrase: String, _ intent: SearchIntent) -> UnderstoodSearch? {
    UnderstoodSearch(intent: intent, phrase: phrase, context: searchContext)
}

struct UnderstoodSearchTests {
    @Test func aPhraseBecomesChipsAndFilters() throws {
        let phrase = "what did I save about design last week on the Mac"
        let intent = SearchIntent(topic: "design", period: .lastWeek, device: "Mac")

        let found = try #require(understand(phrase, intent))

        #expect(found.chips.map(\.title) == ["design", "last week", "MacBook Pro"])
        #expect(found.filters.text == "design")
        #expect(found.filters.deviceID == macbook.id)
        let since = try #require(found.filters.since)
        let until = try #require(found.filters.until)
        #expect(searchCalendar.component(.day, from: since) == 7)
        #expect(searchCalendar.component(.day, from: until) == 14)
    }

    @Test func aRussianPhraseIsMatchedByItsStems() throws {
        let phrase = "что я сохранял про дизайн на прошлой неделе с мака"
        let intent = SearchIntent(topic: "дизайн", period: .lastWeek, device: "MacBook Pro")

        let found = try #require(understand(phrase, intent))

        #expect(found.filters.deviceID == macbook.id)
        #expect(found.filters.since != nil)
    }

    @Test func aSpaceOrTagThePhraseDoesNotNameIsDropped() throws {
        let phrase = "cooking links from my iPhone"
        let intent = SearchIntent(
            topic: "cooking", device: "iPhone", space: "Reading", tags: ["design", "cooking"]
        )

        let found = try #require(understand(phrase, intent))

        #expect(found.filters.space == nil)
        // "cooking" is the topic already, and "design" is not in the phrase.
        #expect(found.filters.tags.isEmpty)
        #expect(found.chips.map(\.title) == ["cooking", "iPhone"])
    }

    @Test func aTagThePhraseNamesIsKept() throws {
        let phrase = "links tagged design from Reading"
        let intent = SearchIntent(space: "reading", tags: ["Design"])

        let found = try #require(understand(phrase, intent))

        #expect(found.filters.tags == ["design"])
        #expect(found.filters.space == "Reading")
        #expect(found.filters.text == nil)
    }

    @Test func aPeriodWithNoWordForATimeIsDropped() {
        let intent = SearchIntent(topic: "finished things", period: .today, status: .done)

        let found = understand("finished things", intent)

        #expect(found?.filters.since == nil)
        #expect(found?.filters.status == .done)
    }

    @Test func aDeviceNamedByItsKindIsFoundWhenTheModelGaveNone() throws {
        let found = try #require(understand("what I saved on my phone", SearchIntent()))

        #expect(found.filters.deviceID == phone.id)
    }

    @Test func nothingButATopicIsNotUnderstood() {
        #expect(understand("garden cities and their streets", SearchIntent(topic: "garden")) == nil)
    }

    @Test func aDeviceThatDoesNotExistIsDropped() {
        let intent = SearchIntent(topic: "tools", device: "Steam Deck")

        #expect(understand("tools from my Steam Deck", intent) == nil)
    }

    @Test func removingAChipTakesOffThatFilterAndTheLastOneEndsIt() throws {
        let intent = SearchIntent(topic: "design", period: .lastWeek, device: "Mac")
        let found = try #require(understand("design last week on the Mac", intent))

        let withoutPeriod = try #require(found.removing(.period))
        #expect(withoutPeriod.filters.since == nil)
        #expect(withoutPeriod.filters.deviceID == macbook.id)

        let withoutTopic = try #require(withoutPeriod.removing(.topic))
        #expect(withoutTopic.filters.text == nil)
        #expect(withoutTopic.removing(.device) == nil)
    }
}

struct SearchFiltersTests {
    private func link(daysAgo: Double, device: Device?, tags: [String] = []) -> Link {
        Link(
            id: LinkID("link"), url: "https://example.com", title: "A link", status: .seen,
            tags: tags, sourceDeviceId: device?.id,
            createdAt: searchNow.addingTimeInterval(-daysAgo * 86_400)
        )
    }

    @Test func theEndOfAPeriodIsExclusiveAndItsStartInclusive() {
        let lastWeek = SearchPeriod.lastWeek.interval(now: searchNow, calendar: searchCalendar)
        let filters = SearchFilters(since: lastWeek.from, until: lastWeek.until)

        // Monday 2026-12-14 noon is after last week; Sunday the 13th noon is inside it.
        #expect(!filters.accepts(link(daysAgo: 1, device: nil)))
        #expect(filters.accepts(link(daysAgo: 2, device: nil)))
        #expect(!filters.accepts(link(daysAgo: 9, device: nil)))
    }

    @Test func everyTagAndTheDeviceMustMatch() {
        let filters = SearchFilters(deviceID: macbook.id, tags: ["design", "css"])

        #expect(filters.accepts(link(daysAgo: 1, device: macbook, tags: ["CSS", "Design"])))
        #expect(!filters.accepts(link(daysAgo: 1, device: macbook, tags: ["design"])))
        #expect(!filters.accepts(link(daysAgo: 1, device: phone, tags: ["design", "css"])))
    }
}

struct SearchPhraseTests {
    @Test func oneOrTwoPlainWordsAreAKeywordSearch() {
        #expect(!SearchPhrase.needsModel("sourdough"))
        #expect(!SearchPhrase.needsModel("garden cities"))
        #expect(!SearchPhrase.needsModel("newsletter"))
    }

    @Test func aCueOrALongerPhraseGoesToTheModel() {
        #expect(SearchPhrase.needsModel("yesterday"))
        #expect(SearchPhrase.needsModel("mac links"))
        #expect(SearchPhrase.needsModel("unread"))
        #expect(SearchPhrase.needsModel("вчера"))
        #expect(SearchPhrase.needsModel("с мака"))
        #expect(SearchPhrase.needsModel("how to bake sourdough"))
    }
}
