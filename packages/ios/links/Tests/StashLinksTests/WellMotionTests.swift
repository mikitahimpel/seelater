import Foundation
import StashAPI
import Testing
@testable import StashLinks

/// A link with `tags`.
private func tagged(_ number: Int, _ tags: [String], title: String? = nil) -> Link {
    var made = link(number, minutesAgo: number, title: title)
    made.tags = tags
    return made
}

/// What the motion on the lists needs from the model: links for More like this, the row Undo
/// brings back, and the demo's arrivals on refresh.
@MainActor
struct WellMotionTests {
    @Test func moreLikeThisFindsLinksSharingATagButNotTheLinkItself() async {
        let links = [
            tagged(1, ["software", "essays"]),
            tagged(2, ["software"]),
            tagged(3, ["essays"]),
            tagged(4, ["cooking"]),
        ]
        let model = LinksModel(service: SampleLinksService(links: links))

        let related = await model.related(to: links[0])

        #expect(related.map(\.id.rawValue) == ["link-2", "link-3"])
        // Their screens open from the carousel, so the model knows them.
        #expect(model.link(LinkID("link-2")) != nil)
    }

    @Test func aLinkWithoutTagsLooksForItsTitle() async {
        let links = [
            tagged(1, [], title: "Sourdough"),
            tagged(2, [], title: "Sourdough at altitude"),
            tagged(3, [], title: "Trams"),
        ]
        let model = LinksModel(service: SampleLinksService(links: links))

        let related = await model.related(to: links[0])

        #expect(related.map(\.id.rawValue) == ["link-2"])
    }

    @Test func undoMarksTheRowThatComesBackUntilItHasRisen() async {
        let links = [tagged(1, []), tagged(2, [])]
        let model = LinksModel(service: SampleLinksService(links: links), undoWindow: .seconds(30))
        await model.reload()
        let deleted = model.feed.links[0]

        let deleting = Task { await model.delete(deleted) }
        while model.notice == nil {
            await Task.yield()
        }
        model.undoDelete()
        deleting.cancel()
        await deleting.value

        #expect(model.restoredID == deleted.id)
        model.restoredRowShown()
        #expect(model.restoredID == nil)
    }

    @Test func anArrivalComesWithTheNextRefreshNotTheFirstLoad() async {
        let arrival = tagged(9, [], title: "Arrived")
        let service = SampleLinksService(links: [tagged(1, [])], arrivals: [arrival])
        let model = LinksModel(service: service)

        await model.reload()
        #expect(model.feed.links.map(\.id.rawValue) == ["link-1"])

        await model.reload()
        #expect(model.feed.links.first?.id == arrival.id)
    }
}
