import Foundation
import Observation
import StashAPI

/// The Today screen's state: the picks, and whether they are fresh or the last snapshot shown
/// while SeeLater can't be reached.
@MainActor
@Observable
public final class TodayModel {
    public private(set) var today: Today?
    public private(set) var isLoading = false
    /// The last load failed. With `today` set, the screen shows the snapshot and says how old.
    public private(set) var failure: DigestFailure?

    @ObservationIgnored private let service: any DigestService
    @ObservationIgnored private let onUnauthorized: @MainActor () async -> Void
    @ObservationIgnored private let onUpdate: @MainActor (Today) async -> Void

    /// `cached` is the last snapshot, shown until the first load ends. `onUpdate` gets every new
    /// Today: the app writes the snapshot for the widget and moves the reminder.
    public init(
        service: any DigestService,
        cached: Today? = nil,
        onUnauthorized: @escaping @MainActor () async -> Void = {},
        onUpdate: @escaping @MainActor (Today) async -> Void = { _ in }
    ) {
        self.service = service
        self.today = cached
        self.onUnauthorized = onUnauthorized
        self.onUpdate = onUpdate
    }

    /// A load has ended since launch, well or not.
    public private(set) var isLoaded = false

    /// The last load failed and the screen shows an older snapshot.
    public var isShowingSnapshot: Bool {
        failure != nil && today != nil
    }

    public func reload() async {
        isLoading = true
        defer {
            isLoading = false
            isLoaded = true
        }
        do {
            let now = Date()
            let finished = today?.finished(carriedTo: now) ?? 0
            let fresh = try await TodayLoader(service: service).load(now: now, finished: finished)
            today = fresh
            failure = nil
            await onUpdate(fresh)
        } catch {
            await handle(error)
        }
    }

    /// The person opened `pick`: a new link becomes seen, here and in the snapshot.
    public func markOpened(_ pick: TodayPick) async {
        guard pick.isNew else {
            return
        }
        do {
            let link = try await service.setStatus(.seen, of: pick.id)
            await replace(pick.id, with: TodayPick(link: link, digestSummary: pick.summary))
        } catch {
            await handle(error)
        }
    }

    /// The widget opened the link `id`: the same as opening its pick here, when it still is one.
    public func markOpened(id: LinkID) async {
        guard let pick = today?.picks.first(where: { $0.id == id }) else {
            return
        }
        await markOpened(pick)
    }

    /// Done: the pick leaves Today at once, counts toward the day's progress, and comes back if
    /// the api says no.
    public func markDone(_ pick: TodayPick) async {
        guard let before = today else {
            return
        }
        let finished = before.finishing(pick.id)
        today = finished
        await onUpdate(finished)
        do {
            _ = try await service.setStatus(.done, of: pick.id)
        } catch {
            if error == .notFound {
                return
            }
            today = before
            await onUpdate(before)
            await handle(error)
        }
    }

    /// Replaces the pick `id` (or drops it, with `nil`) and passes the new Today on.
    private func replace(_ id: LinkID, with pick: TodayPick?) async {
        guard let current = today else {
            return
        }
        let picks = current.picks.compactMap { existing in
            existing.id == id ? pick : existing
        }
        let updated = Today(
            picks: picks,
            newSinceYesterday: current.newSinceYesterday,
            takenAt: current.takenAt,
            finished: current.finished
        )
        today = updated
        await onUpdate(updated)
    }

    private func handle(_ error: DigestFailure) async {
        failure = error
        if error == .unauthorized {
            await onUnauthorized()
        }
    }
}
