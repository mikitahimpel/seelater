import Foundation
import Observation
import SeeLaterAPI
import SeeLaterPlatform

@MainActor
@Observable
public final class LinksModel {
    public static let defaultUndoWindow: Duration = .seconds(4)
    public static let defaultSearchParseTimeout: Duration = .seconds(6)

    public private(set) var feed = LinkFeed(kind: .inbox)
    public private(set) var isLoading = false
    public private(set) var hasReloaded = false
    public private(set) var isLoadingMore = false
    public private(set) var failure: LinksFailure?
    public private(set) var loadMoreFailed = false

    public private(set) var spaces: [SpaceSummary] = []
    public private(set) var devices: [Device] = []

    public var query = ""
    public private(set) var searchResults: [Link]?
    public private(set) var isSearching = false
    public private(set) var searchFailure: LinksFailure?
    public private(set) var understood: UnderstoodSearch?
    private var declinedPhrase: String?

    public private(set) var recentSearches: RecentSearches

    public private(set) var notice: LinkNotice?
    public private(set) var feedback: LinkFeedback?

    private var opened: [LinkID: Link] = [:]
    private var pendingDeletion: Link?
    private var pendingDone: Link?
    private var pendingSearchPosition: Int?
    public private(set) var restoredID: LinkID?
    private static let relatedLimit = 8
    private var feedbackCount = 0
    private var noticeCount = 0

    @ObservationIgnored private let service: any LinksService
    @ObservationIgnored private let devicesService: any DevicesService
    @ObservationIgnored private let onUnauthorized: @MainActor () async -> Void
    @ObservationIgnored private let undoWindow: Duration
    @ObservationIgnored private let recentSearchesStore: any RecentSearchesStore
    @ObservationIgnored private let searchParser: any SearchIntentParsing
    @ObservationIgnored private let searchParseTimeout: Duration
    @ObservationIgnored private let now: @Sendable () -> Date
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let cache: ResponseCache

    public init(
        service: any LinksService,
        devices: any DevicesService = SampleDevicesService(devices: []),
        undoWindow: Duration = LinksModel.defaultUndoWindow,
        recentSearches store: any RecentSearchesStore = InMemoryRecentSearchesStore(),
        searchParser: any SearchIntentParsing = NoSearchIntentParser(),
        searchParseTimeout: Duration = LinksModel.defaultSearchParseTimeout,
        now: @escaping @Sendable () -> Date = { AppClock.now },
        calendar: Calendar = .current,
        cache: ResponseCache = .none,
        onUnauthorized: @escaping @MainActor () async -> Void = {}
    ) {
        self.service = service
        self.devicesService = devices
        self.undoWindow = undoWindow
        self.recentSearchesStore = store
        self.recentSearches = store.load()
        self.searchParser = searchParser
        self.searchParseTimeout = searchParseTimeout
        self.now = now
        self.calendar = calendar
        self.onUnauthorized = onUnauthorized
        self.cache = cache
        self.spaces = cache.load([SpaceSummary].self, named: Self.spacesKey) ?? []
        self.devices = cache.load([Device].self, named: Self.devicesKey) ?? []
        showCachedFeed()
    }

    private static let spacesKey = "spaces"
    private static let devicesKey = "devices"

    private static func feedKey(_ kind: FeedKind, _ space: SpaceName?) -> String {
        "feed-\(kind.rawValue)-\(space?.lowercased() ?? "all")"
    }

    private static func relatedKey(_ id: LinkID) -> String {
        "related-\(id.rawValue)"
    }

    private func showCachedFeed() {
        let key = Self.feedKey(feed.kind, feed.space)
        guard let page = cache.load(LinksPage.self, named: key) else {
            return
        }
        feed.replace(with: page)
    }

    public var commandTargets: [Device] {
        CommandTargets.of(devices)
    }

    public func device(_ id: DeviceID?) -> Device? {
        guard let id else {
            return nil
        }
        return devices.first { $0.id == id }
    }

    // MARK: Feed

    public func show(_ kind: FeedKind) async {
        guard kind != feed.kind else {
            return
        }
        feed = LinkFeed(kind: kind, space: feed.space)
        showCachedFeed()
        await reload()
    }

    public func show(space: SpaceName?) async {
        guard space != feed.space else {
            return
        }
        feed = LinkFeed(kind: feed.kind, space: space)
        showCachedFeed()
        await reload()
    }

    public func reload() async {
        let kind = feed.kind
        let space = feed.space
        isLoading = true
        defer {
            isLoading = false
            hasReloaded = true
        }
        async let extras: Void = loadSpacesAndDevices()
        do {
            let page = try await service.feedPage(kind, space: space, cursor: nil)
            cache.save(page, named: Self.feedKey(kind, space))
            if feed.kind == kind, feed.space == space {
                feed.replace(with: page)
                loadMoreFailed = false
                failure = nil
            }
        } catch {
            await handle(error)
        }
        await extras
    }

    public func loadMore() async {
        guard let cursor = feed.nextCursor, !isLoadingMore, !isLoading else {
            return
        }
        let kind = feed.kind
        let space = feed.space
        isLoadingMore = true
        defer { isLoadingMore = false }
        do {
            let page = try await service.feedPage(kind, space: space, cursor: cursor)
            guard feed.kind == kind, feed.space == space, feed.nextCursor == cursor else {
                return
            }
            feed.append(page)
            loadMoreFailed = false
            failure = nil
        } catch {
            loadMoreFailed = true
            await handle(error)
        }
    }

    private func loadSpacesAndDevices() async {
        if let loaded = try? await service.spaces() {
            spaces = loaded
            cache.save(loaded, named: Self.spacesKey)
        }
        if let loaded = try? await devicesService.devices() {
            devices = loaded
            cache.save(loaded, named: Self.devicesKey)
        }
    }

    // MARK: A link's screen

    public func link(_ id: LinkID) -> Link? {
        if let link = feed.link(id) {
            return link
        }
        if let link = searchResults?.first(where: { $0.id == id }) {
            return link
        }
        return opened[id]
    }

    public func openDetails(_ link: Link) async {
        if opened[link.id] == nil {
            opened[link.id] = link
        }
        if devices.isEmpty, let loaded = try? await devicesService.devices() {
            devices = loaded
            cache.save(loaded, named: Self.devicesKey)
        }
        do {
            let stored = try await service.link(link.id)
            apply(stored)
        } catch {
            if error == .notFound {
                applyDeleted(link.id)
                return
            }
            await handle(error)
        }
    }

    // MARK: Actions

    public func toggleDone(_ link: Link) async {
        let status = LinkStatusChange.toggledDone(link)
        let saved = await setStatus(status, of: link)
        guard saved else {
            return
        }
        signal(.success)
        if status == .done {
            show(LinkNotice(message: "Marked done", systemImage: "checkmark.circle", undo: .done))
            pendingDone = link
        }
    }

    public func undo() {
        switch notice?.undo {
        case .delete:
            undoDelete()
        case .done:
            Task { await undoDone() }
        case nil:
            break
        }
    }

    public func undoDone() async {
        guard notice?.undo == .done, let link = pendingDone else {
            return
        }
        pendingDone = nil
        notice = nil
        if await setStatus(link.status, of: self.link(link.id) ?? link) {
            restoredID = link.id
            signal(.selection)
        }
    }

    public func markOpened(_ link: Link) async {
        guard let status = LinkStatusChange.opened(link) else {
            return
        }
        await setStatus(status, of: link)
    }

    public func delete(_ link: Link) async {
        await commitPendingDeletion()
        pendingSearchPosition = searchResults?.firstIndex { $0.id == link.id }
        applyDeleted(link.id)
        pendingDeletion = link
        signal(.warning)
        show(LinkNotice(message: "Deleted", systemImage: "trash", undo: .delete))
        try? await Task.sleep(for: undoWindow)
        guard pendingDeletion?.id == link.id else {
            return
        }
        await commitPendingDeletion()
    }

    public func undoDelete() {
        guard let link = pendingDeletion else {
            return
        }
        pendingDeletion = nil
        notice = nil
        restoredID = link.id
        apply(link)
        if let position = pendingSearchPosition, var results = searchResults {
            results.insert(link, at: min(position, results.count))
            searchResults = results
        }
        pendingSearchPosition = nil
        signal(.selection)
    }

    public func restoredRowShown() {
        restoredID = nil
    }

    @discardableResult
    public func edit(_ link: Link, title: String, tags: [String]) async -> Bool {
        let change = LinkEdit(title: title, tags: tags, of: link)
        guard change.changesAnything else {
            return true
        }
        do {
            let saved = try await service.edit(link.id, title: change.title, tags: change.tags)
            apply(saved)
            failure = nil
            signal(.success)
            return true
        } catch {
            if error == .notFound {
                applyDeleted(link.id)
            }
            await report(error)
            return false
        }
    }

    public func open(_ link: Link, on device: Device) async {
        do {
            try await devicesService.open(link.url, space: link.space, on: device.id)
            signal(.success)
            show(LinkNotice(message: "Opening on \(device.name)", systemImage: "arrow.up.forward"))
        } catch {
            await report(error)
        }
    }

    public func saved() async {
        signal(.success)
        show(LinkNotice(message: "Link saved", systemImage: "checkmark.circle"))
        await reload()
    }

    public func copied() {
        signal(.success)
        show(LinkNotice(message: "Link copied", systemImage: "doc.on.doc"))
    }

    public func dismissNotice(_ id: Int) {
        guard notice?.id == id else {
            return
        }
        notice = nil
    }

    @discardableResult
    private func setStatus(_ status: LinkStatus, of link: Link) async -> Bool {
        var changed = link
        changed.status = status
        apply(changed)
        do {
            let saved = try await service.setStatus(LinkStatusChange.input(status), of: link.id)
            apply(saved)
            failure = nil
            return true
        } catch {
            if error == .notFound {
                applyDeleted(link.id)
                return false
            }
            apply(link)
            await report(error)
            return false
        }
    }

    private func commitPendingDeletion() async {
        guard let link = pendingDeletion else {
            return
        }
        pendingDeletion = nil
        pendingSearchPosition = nil
        if notice?.offersUndo == true {
            notice = nil
        }
        do {
            try await service.remove(link.id)
            failure = nil
        } catch {
            if error == .notFound {
                return
            }
            apply(link)
            await report(error)
        }
    }

    public func cachedRelated(to link: Link) -> [Link]? {
        cache.load([Link].self, named: Self.relatedKey(link.id))
    }

    public func related(to link: Link) async -> [Link] {
        let queries = link.tags.isEmpty ? [LinkDisplay.title(link)] : Array(link.tags.prefix(2))
        var found: [Link] = []
        for query in queries {
            guard let hits = try? await service.search(query) else {
                continue
            }
            for hit in hits where hit.id != link.id && !found.contains(where: { $0.id == hit.id }) {
                found.append(hit)
            }
        }
        let related = Array(found.prefix(Self.relatedLimit))
        cache.save(related, named: Self.relatedKey(link.id))
        for link in related where self.link(link.id) == nil {
            opened[link.id] = link
        }
        return related
    }

    // MARK: Search

    public var searchSuggestions: SearchSuggestions {
        SearchSuggestions(links: feed.links, now: now())
    }

    public func rememberSearch(_ term: String) {
        recentSearches.add(term)
        recentSearchesStore.save(recentSearches)
    }

    public func clearRecentSearches() {
        recentSearches.clear()
        recentSearchesStore.save(recentSearches)
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public func search() async {
        let text = trimmedQuery
        guard !text.isEmpty else {
            searchResults = nil
            searchFailure = nil
            understood = nil
            declinedPhrase = nil
            return
        }
        isSearching = true
        defer { isSearching = false }
        if let understood, understood.phrase == text {
            await run(understood.filters, for: text)
            return
        }
        understood = nil
        guard declinedPhrase != text, searchParser.isAvailable, SearchPhrase.needsModel(text) else {
            await run(SearchFilters(text: text), for: text)
            return
        }
        async let intent = understand(text)
        await run(SearchFilters(text: text), for: text)
        guard let intent = await intent, trimmedQuery == text else {
            return
        }
        guard let found = UnderstoodSearch(intent: intent, phrase: text, context: searchContext)
        else {
            return
        }
        understood = found
        await run(found.filters, for: text)
    }

    public func removeUnderstood(_ part: UnderstoodSearch.Part) async {
        guard let current = understood else {
            return
        }
        let text = current.phrase
        isSearching = true
        defer { isSearching = false }
        if let rest = current.removing(part) {
            understood = rest
            await run(rest.filters, for: text)
        } else {
            understood = nil
            declinedPhrase = text
            await run(SearchFilters(text: text), for: text)
        }
    }

    private var searchContext: UnderstoodSearch.Context {
        UnderstoodSearch.Context(
            devices: devices,
            spaces: spaces,
            tags: searchSuggestions.tags,
            now: now(),
            calendar: calendar
        )
    }

    private func understand(_ text: String) async -> SearchIntent? {
        let parser = searchParser
        let timeout = searchParseTimeout
        let context = SearchIntentContext(
            now: now(),
            calendar: calendar,
            deviceNames: devices.map(\.name),
            spaceNames: spaces.map(\.name),
            tags: searchSuggestions.tags
        )
        return await withTaskGroup(of: SearchIntent?.self) { group in
            group.addTask { try? await parser.parse(text, context: context) }
            group.addTask {
                try? await Task.sleep(for: timeout)
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
    }

    private func run(_ filters: SearchFilters, for text: String) async {
        do {
            let hits = try await service.search(filters)
            guard trimmedQuery == text else {
                return
            }
            searchResults = hits.filter { $0.id != pendingDeletion?.id }
            searchFailure = nil
        } catch {
            searchFailure = error
            if error == .unauthorized {
                await onUnauthorized()
            }
        }
    }

    // MARK: Changes from elsewhere

    public func apply(_ link: Link) {
        // A write to an observed property re-renders every view that reads it, even when the
        // value is the same; a link's screen refreshes its link while it is being pushed.
        var updated = feed
        updated.apply(link)
        if updated != feed {
            feed = updated
        }
        if let known = opened[link.id], known != link {
            opened[link.id] = link
        }
        guard var results = searchResults else {
            return
        }
        if let index = results.firstIndex(where: { $0.id == link.id }), results[index] != link {
            results[index] = link
            searchResults = results
        }
    }

    public func applyDeleted(_ id: LinkID) {
        feed.remove(id)
        searchResults?.removeAll { $0.id == id }
        opened[id] = nil
    }

    public func apply(_ event: LinkEvent) {
        switch event {
        case .linkUpdated(let update):
            apply(update.link)
        case .linkDeleted(let deletion):
            applyDeleted(deletion.id)
        case .tabsUpdated, .streamReady, .unknown:
            break
        case .deviceUpdated(let update):
            apply(update.device)
        }
    }

    private func apply(_ device: Device) {
        if let index = devices.firstIndex(where: { $0.id == device.id }) {
            devices[index] = device
        } else {
            devices.append(device)
        }
    }

    private func handle(_ error: LinksFailure) async {
        failure = error
        if error == .unauthorized {
            await onUnauthorized()
        }
    }

    private func report(_ error: LinksFailure) async {
        signal(.failure)
        show(LinkNotice(message: error.message, systemImage: "exclamationmark.triangle"))
        await handle(error)
    }

    private func signal(_ kind: LinkFeedback.Kind) {
        feedbackCount += 1
        feedback = LinkFeedback(id: feedbackCount, kind: kind)
    }

    private func show(_ notice: LinkNotice) {
        noticeCount += 1
        var numbered = notice
        numbered.id = noticeCount
        self.notice = numbered
        let id = noticeCount
        let window = undoWindow
        Task { [weak self] in
            try? await Task.sleep(for: window)
            self?.dismissNotice(id)
        }
    }
}
