import Foundation
import SeeLaterAPI
import SeeLaterPlatform
import Testing
@testable import SeeLaterOpenTabs

func ephemeralDefaults(_ groupBy: TabGroupBy? = nil) -> UserDefaults {
    let defaults = UserDefaults(suiteName: "open-tabs-tests-\(UUID().uuidString)") ?? .standard
    if let groupBy {
        defaults.set(groupBy.rawValue, forKey: OpenTabsModel.groupByKey)
    }
    return defaults
}

func tab(_ url: String, title: String? = nil, activeDaysAgo: Double? = nil) -> OpenTab {
    OpenTab(
        url: url,
        title: title ?? "Title of \(url)",
        lastSeenAt: start,
        lastActiveAt: activeDaysAgo.map { start.addingTimeInterval(-$0 * 86_400) }
    )
}

func laptop(_ tabs: [OpenTab], device: Device = device("a")) -> DeviceTabs {
    DeviceTabs(
        device: device,
        snapshot: TabsSnapshot(deviceId: device.id, takenAt: start, tabs: tabs),
        saved: [],
        lastSeenAt: start,
        silent: false
    )
}

struct SiteNameTests {
    @Test func theRegistrableDomainDropsSubdomainsAndWww() {
        #expect(SiteName.registrableDomain(of: "https://www.cos.com/en/orders") == "cos.com")
        #expect(SiteName.registrableDomain(of: "https://track.dpd.com.pl/x") == "dpd.com.pl")
        #expect(SiteName.registrableDomain(of: "https://a.b.example.co.uk/") == "example.co.uk")
        #expect(SiteName.registrableDomain(of: "https://news.capital.com/") == "capital.com")
    }

    @Test func anAddressOrAPageWithoutAHostStaysWhole() {
        #expect(SiteName.registrableDomain(of: "http://192.168.0.10/admin") == "192.168.0.10")
        #expect(SiteName.registrableDomain(of: "http://localhost:3000/") == "localhost")
        #expect(SiteName.registrableDomain(of: "about:blank") == "other")
    }
}

@MainActor
struct SiteGroupingTests {
    func rows(_ urls: [String]) -> [TabRow] {
        var board = OpenTabsBoard()
        board.replace(with: AllTabs(devices: [laptop(urls.map { tab($0) })]))
        return board.sections[0].rows
    }

    @Test func aSiteWithTwoTabsIsAGroupAndTheRestShareOther() {
        let groups = SiteGrouping.groups(rows([
            "https://www.cos.com/a", "https://shop.cos.com/b", "https://dpd.com.pl/x",
            "https://leroy.example/1", "https://leroy.example/2", "https://leroy.example/3",
            "https://capital.com/jobs",
        ]))

        #expect(groups.map(\.name) == ["leroy.example", "cos.com", "Other"])
        #expect(groups.map(\.count) == [3, 2, 2])
        #expect(groups.last?.isOther == true)
        #expect(groups.allSatisfy { $0.isSite })
    }

    @Test func noGroupHasAnEmptyOtherAtTheEnd() {
        let groups = SiteGrouping.groups(rows(["https://a.example/1", "https://a.example/2"]))
        #expect(groups.map(\.name) == ["a.example"])
    }
}

@MainActor
struct OpenTabsGroupingModelTests {
    let urls = [
        "https://cos.example/1", "https://cos.example/2",
        "https://dpd.example/1", "https://dpd.example/2", "https://dpd.example/3",
        "https://once.example/1",
    ]

    func service(extra: [String] = []) -> SampleOpenTabsService {
        SampleOpenTabsService(tabs: AllTabs(devices: [laptop((urls + extra).map { tab($0) })]))
    }

    func topics(_ names: [String: String]) -> FakeTabGrouping {
        FakeTabGrouping { tabs in
            var byName: [String: [String]] = [:]
            for item in tabs {
                if let name = names[item.host] {
                    byName[name, default: []].append(item.id)
                }
            }
            return byName.keys.sorted().map { TabGroupSuggestion(name: $0, tabIDs: byName[$0] ?? []) }
        }
    }

    @Test func withoutTheModelTheGroupsAreSites() async {
        let model = OpenTabsModel(
            service: service(),
            defaults: ephemeralDefaults(.topic), now: { start }
        )
        await model.reload()
        await model.waitForNaming()

        #expect(model.groups.map(\.name) == ["dpd.example", "cos.example", "Other"])
        #expect(!model.isTopical)
    }

    @Test func theListShowsAtOnceAndTopicsArriveAfterward() async {
        let grouping = topics(["cos.example": "COS order", "dpd.example": "Parcel tracking"])
        let model = OpenTabsModel(
            service: service(), grouping: grouping,
            defaults: ephemeralDefaults(.topic), now: { start }
        )
        await model.reload()
        #expect(!model.board.sections.isEmpty)

        await model.waitForNaming()
        #expect(model.groups.map(\.name) == ["Parcel tracking", "COS order", "Other"])
        #expect(model.groups.allSatisfy { !$0.isSite || $0.isOther })
    }

    @Test func onlyNewTabsAreAskedAboutTheSecondTime() async {
        let grouping = topics(["cos.example": "COS order", "dpd.example": "Parcel tracking"])
        let model = OpenTabsModel(
            service: service(), grouping: grouping,
            defaults: ephemeralDefaults(.topic), now: { start }
        )
        await model.reload()
        await model.waitForNaming()
        let firstAsk = await grouping.requests.count

        await model.reload()
        await model.waitForNaming()
        #expect(await grouping.requests.count == firstAsk)

        let more = laptop((urls + ["https://dpd.example/4"]).map { tab($0) })
        let update = TabsUpdated(
            at: start, device: more.device,
            snapshot: TabsSnapshot(
                deviceId: more.device.id, takenAt: start.addingTimeInterval(60),
                tabs: more.snapshot?.tabs ?? []
            ),
            saved: []
        )
        model.apply(.tabsUpdated(update))
        await model.waitForNaming()

        let requests = await grouping.requests
        #expect(requests.count == firstAsk + 1)
        #expect(requests.last?.map(\.id) == ["https://dpd.example/4"])
        #expect(model.groups.first { $0.name == "Parcel tracking" }?.count == 4)
    }

    @Test func tabsTheModelLeftOutLandInOther() async {
        let grouping = topics(["cos.example": "COS order"])
        let model = OpenTabsModel(
            service: service(), grouping: grouping,
            defaults: ephemeralDefaults(.topic), now: { start }
        )
        await model.reload()
        await model.waitForNaming()

        let other = model.groups.last
        #expect(other?.isOther == true)
        #expect(other?.count == 4)
    }

    @Test func aFailingModelFallsBackToSitesAndIsNotAskedAgain() async {
        let grouping = topics([:])
        await grouping.failNext()
        let model = OpenTabsModel(
            service: service(), grouping: grouping,
            defaults: ephemeralDefaults(.topic), now: { start }
        )
        await model.reload()
        await model.waitForNaming()

        #expect(model.groups.first?.name == "dpd.example")
        await model.reload()
        await model.waitForNaming()
        #expect(await grouping.requests.count == 1)
    }

    @Test func aModelThatIsNotAvailableIsNeverAsked() async {
        let grouping = FakeTabGrouping(available: false) { _ in [] }
        let model = OpenTabsModel(
            service: service(), grouping: grouping,
            defaults: ephemeralDefaults(.topic), now: { start }
        )
        await model.reload()
        await model.waitForNaming()
        #expect(await grouping.requests.isEmpty)
    }
}

@MainActor
struct OpenTabsFilterTests {
    func model() async -> (OpenTabsModel, SampleOpenTabsService) {
        let phone = device("b", kind: .ios, mode: .view)
        let all = AllTabs(devices: [
            laptop([
                tab("https://a.example/1", activeDaysAgo: 20),
                tab("https://a.example/2", activeDaysAgo: 1),
                tab("https://b.example/1"),
            ]),
            laptop([tab("https://c.example/1", activeDaysAgo: 30)], device: phone),
        ])
        let service = SampleOpenTabsService(tabs: all)
        let model = OpenTabsModel(service: service, undoWindow: .milliseconds(60),
            defaults: ephemeralDefaults(), now: { start }
        )
        await model.reload()
        return (model, service)
    }

    @Test func tabsAreGroupedByDeviceNewestFirstByDefault() async {
        let (model, _) = await model()
        #expect(model.groupBy == .device)
        #expect(model.groups.map(\.id) == ["device:a", "device:b"])
        #expect(model.groups[0].rows.map(\.tab.url) == [
            "https://a.example/2", "https://a.example/1", "https://b.example/1",
        ])
        #expect(model.groups[1].rows.map(\.tab.url) == ["https://c.example/1"])
    }

    @Test func theChosenGroupingIsKeptForTheNextLaunch() {
        let defaults = ephemeralDefaults()
        let first = OpenTabsModel(service: SampleOpenTabsService(), defaults: defaults)
        first.groupBy = .topic
        let second = OpenTabsModel(service: SampleOpenTabsService(), defaults: defaults)
        #expect(second.groupBy == .topic)
    }

    @Test func olderThanTwoWeeksUsesTheTabsOwnActivityNotTheReportTime() async {
        let (model, _) = await model()
        model.filter.olderThanTwoWeeks = true
        #expect(model.visibleRows.map(\.tab.url) == ["https://a.example/1", "https://c.example/1"])
        #expect(model.oldTabCount == 2)
        #expect(model.groups.map(\.count) == [1, 1])
    }
}

@MainActor
struct OpenTabsBulkTests {
    /// The window is long so the notice's own dismissal never fires during a test; the gate
    /// decides when the undo window ends.
    func model(gate: UndoGate) async -> (OpenTabsModel, SampleOpenTabsService) {
        let all = AllTabs(devices: [
            laptop((1...4).map { tab("https://a.example/\($0)") }),
        ])
        let service = SampleOpenTabsService(tabs: all)
        let model = OpenTabsModel(
            service: service, undoWindow: .seconds(30), waitOutUndo: gate.wait, now: { start }
        )
        await model.reload()
        return (model, service)
    }

    func modelWithoutUndoWindow() async -> (OpenTabsModel, SampleOpenTabsService) {
        let gate = UndoGate()
        await gate.open()
        return await model(gate: gate)
    }

    @Test func closeAllHidesTheTabsAtOnceAndTellsTheApiAfterTheUndoWindow() async {
        let gate = UndoGate()
        let (model, service) = await model(gate: gate)
        let rows = model.visibleRows

        let action = Task { await model.closeAll(rows) }
        await gate.untilWaiting(1)
        #expect(model.visibleRows.isEmpty)
        #expect(model.notice?.offersUndo == true)
        #expect(await service.markedDone.isEmpty)

        await gate.open()
        await action.value
        #expect(await service.markedDone.count == 4)
        #expect(model.notice == nil)
    }

    @Test func undoBringsTheTabsBackAndTheApiIsNeverAsked() async {
        let gate = UndoGate()
        let (model, service) = await model(gate: gate)
        let rows = model.visibleRows

        let action = Task { await model.closeAll(rows) }
        await gate.untilWaiting(1)
        model.undoBulk()
        #expect(model.visibleRows.count == 4)
        #expect(model.notice == nil)

        await gate.open()
        await action.value
        #expect(await service.markedDone.isEmpty)
        #expect(model.visibleRows.count == 4)
    }

    @Test func undoingASingleDoneBringsTheTabBackAndTheApiIsNeverAsked() async {
        let gate = UndoGate()
        let (model, service) = await model(gate: gate)
        let row = model.visibleRows[0]

        let action = Task { await model.markDone(row) }
        await gate.untilWaiting(1)
        #expect(model.visibleRows.count == 3)
        #expect(model.notice?.offersUndo == true)
        model.undoBulk()
        #expect(model.visibleRows.count == 4)

        await gate.open()
        await action.value
        #expect(await service.markedDone.isEmpty)
    }

    @Test func saveAllSavesEveryUnsavedTabAndKeepsThemOpen() async {
        let (model, service) = await modelWithoutUndoWindow()

        await model.saveAll(model.visibleRows)

        #expect(await service.saved.count == 4)
        #expect(model.visibleRows.count == 4)
        #expect(model.visibleRows.allSatisfy { $0.isSaved })
    }

    @Test func aSecondBulkActionCommitsTheFirstAtOnce() async {
        let gate = UndoGate()
        let (model, service) = await model(gate: gate)
        let rows = model.visibleRows

        let first = Task { await model.closeAll(Array(rows.prefix(2))) }
        await gate.untilWaiting(1)
        let second = Task { await model.closeAll(Array(rows.suffix(2))) }
        await gate.untilWaiting(2)

        #expect(await service.markedDone.count == 2)
        await gate.open()
        await first.value
        await second.value
        #expect(await service.markedDone.count == 4)
    }

    @Test func aRefusedTabComesBackAndSaysSo() async {
        let (model, service) = await modelWithoutUndoWindow()
        await service.fail(with: .rateLimited)

        await model.closeAll(model.visibleRows)

        #expect(model.visibleRows.count == 4)
        #expect(model.failedActions == 1)
    }

    @Test func closeSaysWhatReallyClosedAndWhatWasOnlyMarkedDone() async {
        let all = AllTabs(devices: [
            laptop([tab("https://a.example/1"), tab("https://a.example/2")]),
            laptop([tab("https://b.example/1")], device: device("v", kind: .ios, mode: .view)),
        ])
        let model = OpenTabsModel(service: SampleOpenTabsService(tabs: all), now: { start })
        await model.reload()
        let rows = model.visibleRows

        #expect(OpenTabsModel.closeMessage(for: Array(rows.prefix(2))) == "Closed 2 tabs")
        #expect(OpenTabsModel.closeMessage(for: Array(rows.suffix(1))) == "1 tab marked done")
        #expect(OpenTabsModel.closeMessage(for: rows) == "Closed 2 tabs · 1 tab marked done")
    }

    @Test func theDemoDataIsLongMixedAndHasOldTabs() async {
        let model = OpenTabsModel(
            service: SampleOpenTabsService(),
            grouping: SampleTabs.groupingModel(),
            defaults: ephemeralDefaults(.topic),
            now: { SampleOpenTabsService.now }
        )
        await model.reload()
        await model.waitForNaming()

        #expect(model.allRows.count >= 60)
        #expect(model.board.sections.count == 2)
        #expect(model.oldTabCount >= 10)
        #expect(model.groups.map(\.name).contains("Parcel tracking"))
        #expect(Set(model.allRows.map(\.id)).count == model.allRows.count)
    }
}
