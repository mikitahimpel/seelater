import Foundation
import Observation
import SeeLaterAPI
import SeeLaterPlatform

@MainActor
@Observable
public final class TodayModel {
    public static let defaultUndoWindow: Duration = .seconds(4)

    public private(set) var today: Today?
    public private(set) var isLoading = false
    public private(set) var failure: DigestFailure?
    public private(set) var notice: TodayNotice?
    public private(set) var doneCount = 0
    public private(set) var undoneCount = 0

    @ObservationIgnored private var lastDone: (pick: TodayPick, before: Today)?
    @ObservationIgnored private var noticeCount = 0
    @ObservationIgnored private let undoWindow: Duration
    @ObservationIgnored private let service: any DigestService
    @ObservationIgnored private let onUnauthorized: @MainActor () async -> Void
    @ObservationIgnored private let onUpdate: @MainActor (Today) async -> Void

    public init(
        service: any DigestService,
        cached: Today? = nil,
        undoWindow: Duration = TodayModel.defaultUndoWindow,
        onUnauthorized: @escaping @MainActor () async -> Void = {},
        onUpdate: @escaping @MainActor (Today) async -> Void = { _ in }
    ) {
        self.service = service
        self.today = cached
        self.undoWindow = undoWindow
        self.onUnauthorized = onUnauthorized
        self.onUpdate = onUpdate
    }

    public private(set) var isLoaded = false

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
            let now = AppClock.now
            let finished = today?.finished(carriedTo: now) ?? 0
            let fresh = try await TodayLoader(service: service).load(now: now, finished: finished)
            today = fresh
            failure = nil
            await onUpdate(fresh)
        } catch {
            await handle(error)
        }
    }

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

    public func markOpened(id: LinkID) async {
        guard let pick = today?.picks.first(where: { $0.id == id }) else {
            return
        }
        await markOpened(pick)
    }

    public func markDone(_ pick: TodayPick) async {
        guard let before = today else {
            return
        }
        let finished = before.finishing(pick.id)
        today = finished
        await onUpdate(finished)
        do {
            _ = try await service.setStatus(.done, of: pick.id)
            doneCount += 1
            showUndo(for: pick, before: before)
        } catch {
            if error == .notFound {
                return
            }
            today = before
            await onUpdate(before)
            await handle(error)
        }
    }

    public func undoDone() async {
        guard let undoable = lastDone else {
            return
        }
        lastDone = nil
        notice = nil
        let restored = undoable.before
        today = restored
        await onUpdate(restored)
        let status: LinkStatusInput = undoable.pick.isNew ? .new : .seen
        do {
            _ = try await service.setStatus(status, of: undoable.pick.id)
            undoneCount += 1
        } catch {
            if error == .notFound {
                return
            }
            let finished = restored.finishing(undoable.pick.id)
            today = finished
            await onUpdate(finished)
            await handle(error)
        }
    }

    private func showUndo(for pick: TodayPick, before: Today) {
        noticeCount += 1
        let id = noticeCount
        lastDone = (pick, before)
        notice = TodayNotice(id: id, message: "Marked done")
        let window = undoWindow
        Task { [weak self] in
            try? await Task.sleep(for: window)
            guard let self, self.notice?.id == id else {
                return
            }
            self.notice = nil
            self.lastDone = nil
        }
    }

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

public struct TodayNotice: Sendable, Equatable, Identifiable {
    public let id: Int
    public let message: String
}
