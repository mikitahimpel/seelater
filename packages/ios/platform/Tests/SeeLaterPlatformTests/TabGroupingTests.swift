import Testing
@testable import SeeLaterPlatform

struct TabGroupingTests {
    @Test func theFakeAnswersFromItsScriptAndRemembersWhatItWasAsked() async throws {
        let fake = FakeTabGrouping { tabs in
            [TabGroupSuggestion(name: "All", tabIDs: tabs.map(\.id))]
        }
        let tabs = [TabDescription(id: "1", title: "A", host: "example.com")]
        let answer = try await fake.group(tabs, existingNames: [])
        #expect(answer == [TabGroupSuggestion(name: "All", tabIDs: ["1"])])
        #expect(await fake.requests == [tabs])
    }

    @Test func aDeviceWithoutTheModelSaysSo() async {
        let none = UnavailableTabGrouping()
        #expect(await none.isAvailable == false)
        await #expect(throws: TabGroupingError.unavailable) {
            try await none.group([], existingNames: [])
        }
    }

    #if canImport(FoundationModels)
    @Test func theModelsAnswerKeepsOnlyRealTabsOncePerTab() {
        let batch = (1...3).map { TabDescription(id: "t\($0)", title: "T", host: "example.com") }
        let content = OnDeviceTabGrouping.TabTopics(groups: [
            .init(name: " Parcels ", tabNumbers: [1, 9, 2]),
            .init(name: "Again", tabNumbers: [2]),
            .init(name: "", tabNumbers: [3]),
        ])
        let result = OnDeviceTabGrouping.suggestions(from: content, batch: batch)
        #expect(result == [TabGroupSuggestion(name: "Parcels", tabIDs: ["t1", "t2"])])
    }

    @Test func batchesOfTheSameNameBecomeOneGroup() {
        let combined = OnDeviceTabGrouping.combine([
            TabGroupSuggestion(name: "Parcels", tabIDs: ["a"]),
            TabGroupSuggestion(name: "parcels", tabIDs: ["b"]),
        ])
        #expect(combined == [TabGroupSuggestion(name: "Parcels", tabIDs: ["a", "b"])])
    }
    #endif
}
