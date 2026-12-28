import Foundation
import SeeLaterAPI
import Testing

@testable import SeeLaterDigest

@MainActor
@Suite("TodayModel")
struct TodayModelTests {
    @MainActor
    final class Updates {
        var all: [Today] = []
    }

    @Test func aLoadShowsThePicksAndPassesThemOn() async {
        let updates = Updates()
        let model = TodayModel(
            service: SampleDigestService(),
            onUpdate: { updates.all.append($0) }
        )
        await model.reload()
        #expect(model.today?.picks.count == 3)
        #expect(model.failure == nil)
        #expect(updates.all.count == 1)
    }

    @Test func offlineKeepsTheSnapshot() async {
        let service = SampleDigestService()
        await service.fail(with: .unreachable)
        let cached = SampleDigestService.today
        let model = TodayModel(service: service, cached: cached)
        await model.reload()
        #expect(model.today == cached)
        #expect(model.isShowingSnapshot)
        #expect(model.failure == .unreachable)
    }

    @Test func aNewAccountIsEmpty() async {
        let model = TodayModel(service: SampleDigestService.empty())
        await model.reload()
        #expect(model.today?.isEmpty == true)
        #expect(model.isLoaded)
    }

    @Test func doneTakesAPickOutAndTellsTheApi() async throws {
        let service = SampleDigestService()
        let model = TodayModel(service: service)
        await model.reload()
        let first = try #require(model.today?.picks.first)
        await model.markDone(first)
        #expect(model.today?.picks.contains(first) == false)
        let changes = await service.statusChanges
        #expect(changes.map(\.0) == [first.id])
        #expect(changes.map(\.1) == [.done])
    }

    @Test func undoPutsThePickBackAndRestoresItsStatus() async throws {
        let service = SampleDigestService()
        let model = TodayModel(service: service)
        await model.reload()
        let before = try #require(model.today)
        let first = try #require(before.picks.first)
        await model.markDone(first)
        #expect(model.notice?.message == "Marked done")

        await model.undoDone()

        #expect(model.today == before)
        #expect(model.notice == nil)
        let changes = await service.statusChanges
        #expect(changes.map(\.1) == [.done, first.isNew ? .new : .seen])
    }

    @Test func theUndoOfferExpires() async throws {
        let model = TodayModel(service: SampleDigestService(), undoWindow: .milliseconds(30))
        await model.reload()
        await model.markDone(try #require(model.today?.picks.first))
        #expect(model.notice != nil)
        // A loaded CI runner can start the expiry task late, so wait for it rather than a fixed time.
        let deadline = ContinuousClock.now + .seconds(5)
        while model.notice != nil, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(model.notice == nil)
    }

    @Test func doneCountsTowardTheDayAndAReloadKeepsItsThree() async throws {
        let service = SampleDigestService()
        let model = TodayModel(service: service)
        await model.reload()
        let first = try #require(model.today?.picks.first)
        await model.markDone(first)
        #expect(model.today?.finished == 1)
        #expect(model.today?.progressLine == "1 of 3 read")

        await model.reload()
        #expect(model.today?.finished == 1)
        #expect(model.today?.picks.count == Today.pickLimit - 1)
        #expect(model.today?.picks.contains(where: { $0.id == first.id }) == false)
    }

    @Test func readingEveryPickIsAllCaughtUp() async throws {
        let model = TodayModel(service: SampleDigestService())
        await model.reload()
        for pick in model.today?.picks ?? [] {
            await model.markDone(pick)
        }
        #expect(model.today?.isCaughtUp == true)
        #expect(model.today?.progress == 1)
    }

    @Test func aFailedDoneBringsThePickBack() async throws {
        let service = SampleDigestService()
        let model = TodayModel(service: service)
        await model.reload()
        let first = try #require(model.today?.picks.first)
        await service.fail(with: .unreachable)
        await model.markDone(first)
        #expect(model.today?.picks.first == first)
        #expect(model.failure == .unreachable)
    }

    @Test func openingANewPickMakesItSeen() async throws {
        let model = TodayModel(service: SampleDigestService())
        await model.reload()
        let first = try #require(model.today?.picks.first)
        #expect(first.isNew)
        await model.markOpened(first)
        #expect(model.today?.picks.first?.isNew == false)
    }

    @Test func unauthorizedAsksTheAppToCheckTheToken() async {
        let service = SampleDigestService()
        await service.fail(with: .unauthorized)
        var asked = false
        let model = TodayModel(service: service, onUnauthorized: { asked = true })
        await model.reload()
        #expect(asked)
    }
}
