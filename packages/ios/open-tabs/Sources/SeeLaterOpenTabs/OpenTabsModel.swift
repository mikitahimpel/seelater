import Foundation
import Observation
import SeeLaterAPI
import SeeLaterPlatform

@MainActor
@Observable
public final class OpenTabsModel {
    static let maxTitleLength = 1000
    public static let defaultUndoWindow: Duration = .seconds(5)

    public private(set) var board = OpenTabsBoard()
    public private(set) var isLoading = false
    public private(set) var hasReloaded = false
    public private(set) var failure: OpenTabsFailure?
    public private(set) var succeededActions = 0
    public private(set) var failedActions = 0

    public var filter = TabFilter()
    public var groupBy: TabGroupBy {
        didSet {
            defaults.set(groupBy.rawValue, forKey: Self.groupByKey)
        }
    }
    public private(set) var notice: OpenTabsNotice?
    public private(set) var feedback: OpenTabsFeedback?
    public private(set) var isNaming = false
    public var isTopical: Bool { !topicNames.isEmpty }

    private var topicNames: [String: String] = [:]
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
    @ObservationIgnored private let waitOutUndo: UndoWait
    @ObservationIgnored private let cache: ResponseCache

    private static let boardKey = "open-tabs"
    private static let topicsKey = "open-tabs-topics"

    /// Waits while a bulk action can still be undone; tests hold it open until they let it end.
    public typealias UndoWait = @Sendable (Duration) async -> Void

    public static let sleepOutUndo: UndoWait = { window in
        try? await Task.sleep(for: window)
    }

    public init(
        service: any OpenTabsService,
        grouping: any TabGrouping = UnavailableTabGrouping(),
        undoWindow: Duration = OpenTabsModel.defaultUndoWindow,
        waitOutUndo: @escaping UndoWait = OpenTabsModel.sleepOutUndo,
        defaults: UserDefaults = .standard,
        cache: ResponseCache = .none,
        onUnauthorized: @escaping @MainActor () async -> Void = {},
        now: @escaping @Sendable () -> Date = { AppClock.now }
    ) {
        self.defaults = defaults
        self.groupBy = defaults.string(forKey: Self.groupByKey).flatMap(TabGroupBy.init) ?? .device
        self.service = service
        self.grouping = grouping
        self.undoWindow = undoWindow
        self.waitOutUndo = waitOutUndo
        self.onUnauthorized = onUnauthorized
        self.now = now
        self.cache = cache
        if let all = cache.load(AllTabs.self, named: Self.boardKey) {
            board.replace(with: all)
        }
        self.topicNames = cache.load([String: String].self, named: Self.topicsKey) ?? [:]
    }

    public func reload() async {
        isLoading = true
        defer {
            isLoading = false
            hasReloaded = true
        }
        do {
            let all = try await service.all()
            cache.save(all, named: Self.boardKey)
            board.replace(with: all)
            failure = nil
            startNaming()
        } catch {
            await handle(error)
        }
    }

    public func apply(_ event: LinkEvent) {
        switch event {
        case .tabsUpdated(let update):
            board.apply(update)
            startNaming()
        case .deviceUpdated(let update):
            board.apply(update)
        case .linkUpdated, .linkDeleted, .streamReady, .unknown:
            break
        }
    }

    // MARK: - Groups

    var allRows: [TabRow] {
        board.sections.flatMap(\.rows)
    }

    public var visibleRows: [TabRow] {
        let current = now()
        return allRows.filter { filter.accepts($0, now: current) }
    }

    public var groups: [TabGroup] {
        groups(of: visibleRows)
    }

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

    public var oldTabCount: Int {
        let current = now()
        return allRows.filter { TabFilter.isOld($0.tab, now: current) }.count
    }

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
            for description in descriptions where named[description.id] == nil {
                named[description.id] = TabGroups.otherName
            }
            topicNames = named
            cache.save(named, named: Self.topicsKey)
        } catch {
            failedURLs.formUnion(descriptions.map(\.id))
        }
    }

    // MARK: - One tab

    public func markDone(_ row: TabRow) async {
        await closeAll([row])
    }

    public func save(_ row: TabRow) async {
        guard !row.isSaved else {
            return
        }
        _ = await sendSave(row)
    }

    @discardableResult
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
        await waitOutUndo(undoWindow)
        guard pending?.id == id else {
            return
        }
        await commitPending()
    }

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
        await waitOutUndo(undoWindow)
        guard pending?.id == id else {
            return
        }
        await commitPending()
    }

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

private struct PendingBulk {
    enum Kind {
        case close
        case save
    }

    let id: Int
    let kind: Kind
    let rows: [TabRow]
}

public struct OpenTabsNotice: Sendable, Equatable, Identifiable {
    public let id: Int
    public let message: String
    public let systemImage: String
    public let offersUndo: Bool
}

public struct OpenTabsFeedback: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        case success
        case selection
    }

    public let id: Int
    public let kind: Kind
}
