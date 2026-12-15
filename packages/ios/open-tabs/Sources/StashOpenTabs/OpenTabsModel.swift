import Foundation
import Observation
import StashAPI
import StashPlatform

/// The state of Open now and what a person does to a tab.
@MainActor
@Observable
public final class OpenTabsModel {
    /// The longest title the api takes for a saved link.
    static let maxTitleLength = 1000
    /// How long Undo stays on screen after a whole group is closed or saved, before the api is
    /// asked.
    public static let defaultUndoWindow: Duration = .seconds(5)

    public private(set) var board = OpenTabsBoard()
    public private(set) var isLoading = false
    /// The last thing that failed, for a line over the list. Cleared by the next success.
    public private(set) var failure: OpenTabsFailure?
    /// How many Done and Save the api took, and how many it refused: a haptic for each.
    public private(set) var succeededActions = 0
    public private(set) var failedActions = 0

    /// Which tabs the list shows: all of them, or only the old ones.
    public var filter = TabFilter()
    /// What the sections are; kept between launches.
    public var groupBy: TabGroupBy {
        didSet {
            defaults.set(groupBy.rawValue, forKey: Self.groupByKey)
        }
    }
    /// The message over the screen after a bulk action, with Undo while the api has not been asked.
    public private(set) var notice: OpenTabsNotice?
    /// A haptic for starting and undoing a bulk action; each action makes a new value.
    public private(set) var feedback: OpenTabsFeedback?
    /// Whether the on-device model is working on names now.
    public private(set) var isNaming = false
    /// Whether any tab has a topic from the model: false means the groups are the sites.
    public var isTopical: Bool { !topicNames.isEmpty }

    /// The topic the model gave each url, kept while the app runs so only new tabs are asked.
    private var topicNames: [String: String] = [:]
    /// Urls the model failed on: not asked again until the app restarts.
    @ObservationIgnored private var failedURLs: Set<String> = []
    @ObservationIgnored private var namingAgain = false
    @ObservationIgnored private var namingTask: Task<Void, Never>?
    @ObservationIgnored private var pending: PendingBulk?
    @ObservationIgnored private var noticeCount = 0
    @ObservationIgnored private var feedbackCount = 0

    nonisolated static let groupByKey = "openNow.groupBy"

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let service: any OpenTabsService
    @ObservationIgnored private let grouping: any TabGrouping
    @ObservationIgnored private let onUnauthorized: @MainActor () async -> Void
    @ObservationIgnored private let now: @Sendable () -> Date
    @ObservationIgnored private let undoWindow: Duration

    public init(
        service: any OpenTabsService,
        grouping: any TabGrouping = UnavailableTabGrouping(),
        undoWindow: Duration = OpenTabsModel.defaultUndoWindow,
        defaults: UserDefaults = .standard,
        onUnauthorized: @escaping @MainActor () async -> Void = {},
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.defaults = defaults
        self.groupBy = defaults.string(forKey: Self.groupByKey).flatMap(TabGroupBy.init) ?? .device
        self.service = service
        self.grouping = grouping
        self.undoWindow = undoWindow
        self.onUnauthorized = onUnauthorized
        self.now = now
    }

    /// Asks for every device's tabs again: on first show, pull to refresh, and after a gap in the
    /// live stream (tabs have no catch-up by time).
    public func reload() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let all = try await service.all()
            board.replace(with: all)
            failure = nil
            startNaming()
        } catch {
            await handle(error)
        }
    }

    /// The tab events of the live stream; the link events are for the Inbox.
    public func apply(_ event: LinkEvent) {
        switch event {
        case .tabsUpdated(let update):
            board.apply(update)
            startNaming()
        case .deviceUpdated(let update):
            board.apply(update)
        case .linkUpdated, .linkDeleted, .streamReady:
            break
        }
    }

    // MARK: - Groups

    /// Every row of every device, the filter not applied.
    var allRows: [TabRow] {
        board.sections.flatMap(\.rows)
    }

    /// The rows the filter lets through.
    public var visibleRows: [TabRow] {
        let current = now()
        return allRows.filter { filter.accepts($0, now: current) }
    }

    /// The groups of the visible rows: one per device, or by topic where the model named them and
    /// by site for the rest.
    public var groups: [TabGroup] {
        groups(of: visibleRows)
    }

    /// How many groups there are with no filter, for the header's subtitle.
    public var totalGroupCount: Int {
        groups(of: allRows).count
    }

    private func groups(of rows: [TabRow]) -> [TabGroup] {
        switch groupBy {
        case .device:
            TabGroups.byDevice(sections: board.sections, rows: rows)
        case .topic:
            TabGroups.make(rows: rows, topicNames: topicNames)
        }
    }

    /// How many tabs are old.
    public var oldTabCount: Int {
        let current = now()
        return allRows.filter { TabFilter.isOld($0.tab, now: current) }.count
    }

    /// Asks the model to name the tabs it has not named yet, without holding anything up: the
    /// list is already on screen, and the groups change when the answer comes.
    func startNaming() {
        guard namingTask == nil else {
            namingAgain = true
            return
        }
        namingTask = Task { [weak self] in
            await self?.name()
            self?.namingTask = nil
        }
    }

    /// Waits for the model to finish naming (tests and screenshots).
    public func waitForNaming() async {
        await namingTask?.value
    }

    private func name() async {
        guard await grouping.isAvailable else {
            return
        }
        isNaming = true
        defer { isNaming = false }
        repeat {
            namingAgain = false
            let unnamed = unnamedRows()
            guard !unnamed.isEmpty else {
                return
            }
            await nameBatch(unnamed)
        } while namingAgain
    }

    private func unnamedRows() -> [TabRow] {
        var seen: Set<String> = []
        return allRows.filter { row in
            let url = row.tab.url
            return topicNames[url] == nil && !failedURLs.contains(url) && seen.insert(url).inserted
        }
    }

    private func nameBatch(_ rows: [TabRow]) async {
        let descriptions = rows.map { row in
            TabDescription(
                id: row.tab.url,
                title: Self.title(of: row) ?? SiteName.registrableDomain(of: row.tab.url),
                host: SiteName.registrableDomain(of: row.tab.url)
            )
        }
        let existing = Array(Set(topicNames.values.filter { $0 != TabGroups.otherName })).sorted()
        do {
            let suggestions = try await grouping.group(descriptions, existingNames: existing)
            var named = topicNames
            for suggestion in suggestions {
                for id in suggestion.tabIDs {
                    named[id] = suggestion.name
                }
            }
            // What the model left out belongs to no topic: "Other", and not asked about again.
            for description in descriptions where named[description.id] == nil {
                named[description.id] = TabGroups.otherName
            }
            topicNames = named
        } catch {
            failedURLs.formUnion(descriptions.map(\.id))
        }
    }

    // MARK: - One tab

    /// Done: saves the tab as a done link and closes it on its device when Stash may. A tab that
    /// closes leaves at once and stays away until the device reports without it, or comes back if
    /// the api says no. A tab on a device Stash can't control stays open, so its row stays and
    /// says Saved, as on the web.
    public func markDone(_ row: TabRow) async {
        guard !row.silent else {
            return
        }
        if row.closesOnDone {
            board.hide(row, since: now())
        }
        await sendDone(row)
    }

    /// Saves the tab and leaves it open; the row says Saved.
    public func save(_ row: TabRow) async {
        guard !row.isSaved else {
            return
        }
        _ = await sendSave(row)
    }

    @discardableResult
    /// `hapticFollows` is false inside a bulk action, which has its own single haptic.
    private func sendDone(_ row: TabRow, hapticFollows: Bool = true) async -> Bool {
        let request = ArchiveTab(
            deviceId: row.deviceID,
            url: row.tab.url,
            title: Self.title(of: row),
            space: row.tab.space
        )
        do {
            let link = try await service.markDone(request)
            if !row.closesOnDone {
                board.markSaved(row, as: link.id)
            }
            failure = nil
            if hapticFollows { succeededActions += 1 }
            return true
        } catch {
            board.reveal(row)
            if hapticFollows { failedActions += 1 }
            await handle(error)
            return false
        }
    }

    @discardableResult
    private func sendSave(_ row: TabRow, hapticFollows: Bool = true) async -> Bool {
        let request = SaveLinkInput(
            url: row.tab.url,
            title: Self.title(of: row),
            deviceId: row.deviceID,
            space: row.tab.space
        )
        do {
            let linkID = try await service.save(request)
            board.markSaved(row, as: linkID)
            failure = nil
            if hapticFollows { succeededActions += 1 }
            return true
        } catch {
            if hapticFollows { failedActions += 1 }
            await handle(error)
            return false
        }
    }

    // MARK: - A whole group

    /// Done for every tab of `rows`. The tabs that close leave the list at once and Undo is offered
    /// for `undoWindow`; only then are the devices and the api asked. A second bulk action in that
    /// time commits the first right away.
    public func closeAll(_ rows: [TabRow]) async {
        let closable = rows.filter { !$0.silent }
        guard !closable.isEmpty else {
            return
        }
        await commitPending()
        let id = nextNoticeID()
        let action = PendingBulk(id: id, kind: .close, rows: closable)
        pending = action
        for row in closable where row.closesOnDone {
            board.hide(row, since: now())
        }
        show(message: Self.closeMessage(for: closable), systemImage: "xmark.circle", id: id)
        signal(.success)
        try? await Task.sleep(for: undoWindow)
        guard pending?.id == id else {
            return
        }
        await commitPending()
    }

    /// Save for every tab of `rows` that is not saved yet, with the same Undo window.
    public func saveAll(_ rows: [TabRow]) async {
        let unsaved = rows.filter { !$0.isSaved }
        guard !unsaved.isEmpty else {
            return
        }
        await commitPending()
        let id = nextNoticeID()
        pending = PendingBulk(id: id, kind: .save, rows: unsaved)
        let tabs = unsaved.count == 1 ? "1 tab" : "\(unsaved.count) tabs"
        show(message: "Saving \(tabs) to Inbox", systemImage: "tray.and.arrow.down", id: id)
        signal(.success)
        try? await Task.sleep(for: undoWindow)
        guard pending?.id == id else {
            return
        }
        await commitPending()
    }

    /// Takes back the bulk action whose Undo is on screen.
    public func undoBulk() {
        guard let action = pending else {
            return
        }
        pending = nil
        notice = nil
        if action.kind == .close {
            for row in action.rows {
                board.reveal(row)
            }
        }
        signal(.selection)
    }

    /// Does what the pending bulk action says now: nothing more to undo.
    private func commitPending() async {
        guard let action = pending else {
            return
        }
        pending = nil
        notice = nil
        var failed = false
        for row in action.rows {
            let sent = switch action.kind {
            case .close:
                await sendDone(row, hapticFollows: false)
            case .save:
                await sendSave(row, hapticFollows: false)
            }
            failed = failed || !sent
        }
        if failed {
            failedActions += 1
            show(message: "Some tabs didn't go through", systemImage: "exclamationmark.triangle")
        }
    }

    /// What Close all says: the tabs that really close on their device, and the ones on a device
    /// Stash can't control, which are only marked done and stay open there.
    static func closeMessage(for rows: [TabRow]) -> String {
        let closing = rows.filter(\.closesOnDone).count
        let marked = rows.count - closing
        let closed = closing == 1 ? "Closed 1 tab" : "Closed \(closing) tabs"
        let done = marked == 1 ? "1 tab marked done" : "\(marked) tabs marked done"
        switch (closing, marked) {
        case (_, 0):
            return closed
        case (0, _):
            return done.prefix(1).uppercased() + done.dropFirst()
        default:
            return "\(closed) · \(done)"
        }
    }

    private func nextNoticeID() -> Int {
        noticeCount += 1
        return noticeCount
    }

    /// Shows `message` and takes it away after `undoWindow`, unless another took its place.
    private func show(message: String, systemImage: String, id: Int? = nil) {
        let number = id ?? nextNoticeID()
        notice = OpenTabsNotice(
            id: number, message: message, systemImage: systemImage, offersUndo: id != nil
        )
        let window = undoWindow
        Task { [weak self] in
            try? await Task.sleep(for: window)
            guard let self, self.notice?.id == number else {
                return
            }
            self.notice = nil
        }
    }

    private func signal(_ kind: OpenTabsFeedback.Kind) {
        feedbackCount += 1
        feedback = OpenTabsFeedback(id: feedbackCount, kind: kind)
    }

    static func title(of row: TabRow) -> String? {
        guard let title = row.tab.title, !title.isEmpty else {
            return nil
        }
        return String(title.prefix(maxTitleLength))
    }

    private func handle(_ error: OpenTabsFailure) async {
        failure = error
        if error == .unauthorized {
            await onUnauthorized()
        }
    }
}

/// A bulk action the person can still undo.
private struct PendingBulk {
    enum Kind {
        case close
        case save
    }

    let id: Int
    let kind: Kind
    let rows: [TabRow]
}

/// A short message over Open now after a bulk action.
public struct OpenTabsNotice: Sendable, Equatable, Identifiable {
    public let id: Int
    public let message: String
    public let systemImage: String
    public let offersUndo: Bool
}

/// What a haptic should feel like after a bulk action; each action makes a new `id`.
public struct OpenTabsFeedback: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        /// A group is closed or saved: the action went in.
        case success
        /// Undo.
        case selection
    }

    public let id: Int
    public let kind: Kind
}
