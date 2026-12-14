import Foundation
import StashAPI
import Testing
@testable import StashLinks

/// A link in `space`, saved from `device`.
private func link(
    _ number: Int,
    _ status: LinkStatus = .new,
    minutesAgo: Int,
    space: String?,
    from device: DeviceID? = nil,
    tags: [String] = []
) -> Link {
    var made = StashLinksTests.link(number, status, minutesAgo: minutesAgo)
    made.space = space.map { Space(name: $0) }
    made.sourceDeviceId = device
    made.tags = tags
    return made
}

@MainActor
struct LinkDetailsTests {
    let links = [
        link(1, minutesAgo: 1, space: "Work", from: SampleDevicesService.laptopID, tags: ["a"]),
        link(2, .seen, minutesAgo: 2, space: "Reading"),
        link(3, minutesAgo: 3, space: "work"),
        link(4, minutesAgo: 4, space: nil),
    ]

    // MARK: Spaces

    @Test func aSpaceKeepsTheFeedToItsLinksIgnoringCase() async {
        let model = LinksModel(service: SampleLinksService(links: links))
        await model.reload()
        #expect(model.spaces.map(\.name) == ["Work", "Reading"])
        #expect(model.spaces.map(\.linkCount) == [2, 1])

        await model.show(space: "Work")
        #expect(model.feed.links.map(\.id.rawValue) == ["link-1", "link-3"])

        await model.show(.done)
        #expect(model.feed.space == "Work")
        #expect(model.feed.links.isEmpty)

        await model.show(.inbox)
        await model.show(space: nil)
        #expect(model.feed.links.count == 4)
    }

    @Test func aLinkThatMovesToAnotherSpaceLeavesTheFilteredFeed() async {
        let model = LinksModel(service: SampleLinksService(links: links))
        await model.show(space: "Reading")
        var moved = links[1]
        moved.space = Space(name: "Work")

        model.apply(moved)

        #expect(model.feed.links.isEmpty)
    }

    // MARK: Delete and Undo

    @Test func undoBringsTheLinkBackAndNothingIsDeleted() async {
        let service = SampleLinksService(links: links)
        let model = LinksModel(service: service, undoWindow: .seconds(30))
        await model.reload()
        let deleted = model.feed.links[0]

        let deleting = Task { await model.delete(deleted) }
        while model.notice == nil {
            await Task.yield()
        }
        #expect(model.notice?.offersUndo == true)
        #expect(model.feed.link(deleted.id) == nil)
        #expect(model.feedback?.kind == .warning)

        model.undoDelete()
        deleting.cancel()
        await deleting.value

        #expect(model.feed.links.first?.id == deleted.id)
        #expect(model.notice == nil)
        let stored = try? await service.link(deleted.id)
        #expect(stored != nil)
    }

    @Test func undoInSearchPutsTheHitBackWhereItWas() async {
        let model = LinksModel(service: SampleLinksService(links: links), undoWindow: .seconds(30))
        model.query = "Link"
        await model.search()
        let hits = model.searchResults?.map(\.id) ?? []
        let deleted = links[1]

        let deleting = Task { await model.delete(deleted) }
        while model.notice == nil {
            await Task.yield()
        }
        #expect(model.searchResults?.contains { $0.id == deleted.id } == false)
        model.undoDelete()
        deleting.cancel()
        await deleting.value

        #expect(model.searchResults?.map(\.id) == hits)
    }

    @Test func aChangedLinkOutsideTheHitsStaysOutOfThem() async {
        let model = LinksModel(service: SampleLinksService(links: links))
        model.query = "Link 1"
        await model.search()
        await model.openDetails(links[3])

        #expect(model.searchResults?.map(\.id.rawValue) == ["link-1"])
    }

    @Test func aSecondDeleteDeletesTheFirstAtOnce() async {
        let service = SampleLinksService(links: links)
        let model = LinksModel(service: service, undoWindow: .seconds(30))
        await model.reload()
        let first = model.feed.links[0]
        let second = model.feed.links[1]

        let firstDelete = Task { await model.delete(first) }
        while model.notice == nil {
            await Task.yield()
        }
        let secondDelete = Task { await model.delete(second) }
        while (try? await service.link(first.id)) != nil {
            await Task.yield()
        }
        model.undoDelete()
        firstDelete.cancel()
        secondDelete.cancel()
        await firstDelete.value
        await secondDelete.value

        #expect(model.feed.link(first.id) == nil)
        #expect(model.feed.link(second.id) != nil)
    }

    // MARK: A link's screen

    @Test func openingALinksScreenLoadsTheStoredLinkAndTheDevices() async {
        let service = SampleLinksService(links: links)
        let model = LinksModel(service: service, devices: SampleDevicesService())
        let search = links[3]
        _ = try? await service.edit(search.id, title: "Stored title", tags: nil)

        await model.openDetails(search)

        #expect(model.link(search.id)?.title == "Stored title")
        #expect(model.device(SampleDevicesService.laptopID)?.name == "Work laptop")
    }

    @Test func aLinkDeletedElsewhereLeavesItsScreen() async {
        let model = LinksModel(service: SampleLinksService(links: []))
        let gone = links[0]

        await model.openDetails(gone)

        #expect(model.link(gone.id) == nil)
    }

    @Test func editSendsOnlyWhatChangedCleanedUp() async {
        let service = SampleLinksService(links: links)
        let model = LinksModel(service: service)
        await model.reload()
        let original = model.feed.links[0]

        let saved = await model.edit(original, title: "  ", tags: ["a", " New ", "new", ""])

        #expect(saved)
        let edits = await service.edits
        #expect(edits.count == 1)
        #expect(edits.first?.1 == nil)
        #expect(edits.first?.2 == ["a", "new"])
        #expect(model.feed.links[0].tags == ["a", "new"])
        #expect(model.feedback?.kind == .success)
    }

    @Test func anEditThatChangesNothingAsksNothing() async {
        let service = SampleLinksService(links: links)
        let model = LinksModel(service: service)
        await model.reload()
        let original = model.feed.links[0]

        let saved = await model.edit(original, title: original.title ?? "", tags: original.tags)

        #expect(saved)
        #expect(await service.edits.isEmpty)
    }

    // MARK: Open on another device

    @Test func onlyABrowserInControlModeIsOffered() async {
        let model = LinksModel(
            service: SampleLinksService(links: links),
            devices: SampleDevicesService()
        )
        await model.reload()

        #expect(model.commandTargets.map(\.name) == ["Work laptop"])
    }

    @Test func openOnADeviceSendsTheLinkWithItsSpace() async {
        let devices = SampleDevicesService()
        let model = LinksModel(service: SampleLinksService(links: links), devices: devices)
        await model.reload()
        let laptop = model.commandTargets[0]

        await model.open(links[0], on: laptop)

        let opened = await devices.opened
        #expect(opened == [
            SampleDevicesService.Opened(
                url: links[0].url,
                space: Space(name: "Work"),
                device: SampleDevicesService.laptopID
            ),
        ])
        #expect(model.notice?.message == "Opening on Work laptop")
        #expect(model.feedback?.kind == .success)
    }

    @Test func aRefusedOpenSaysWhy() async throws {
        let devices = SampleDevicesService()
        let model = LinksModel(service: SampleLinksService(links: links), devices: devices)
        await model.reload()
        let home = try #require(model.devices.first { $0.name == "Home desktop" })

        await model.open(links[0], on: home)

        #expect(model.notice?.message.contains("view only") == true)
        #expect(model.feedback?.kind == .failure)
        #expect(await devices.opened.isEmpty)
    }

    @Test func aDeviceChangedElsewhereChangesWhatIsOffered() async throws {
        let model = LinksModel(
            service: SampleLinksService(links: links),
            devices: SampleDevicesService()
        )
        await model.reload()
        var home = try #require(model.devices.first { $0.name == "Home desktop" })
        home.mode = .control

        model.apply(.deviceUpdated(DeviceUpdated(at: Date(), device: home)))

        #expect(model.commandTargets.map(\.name) == ["Home desktop", "Work laptop"])
    }
}

struct LinkEditTests {
    @Test func tagsAreLowerCaseTrimmedAndOnce() {
        #expect(LinkEdit.cleanTags([" Swift ", "swift", "", "  ", "iOS"]) == ["swift", "ios"])
        let long = String(repeating: "a", count: 80)
        #expect(LinkEdit.cleanTags([long]).first?.count == LinkEdit.maxTagLength)
    }
}
