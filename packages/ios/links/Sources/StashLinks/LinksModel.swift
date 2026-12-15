import Foundation
import Observation
import StashAPI
import StashPlatform

/// The state of the Inbox, of search and of a link's screen, and what a person does to a link
/// from any of them. The screens read this one model, so a link marked done on its screen leaves
/// the Inbox too, and a change from the live stream reaches all of them.
@MainActor
@Observable
public final class LinksModel {
    /// How long Undo stays on screen after Delete before the link is deleted on the api.
    public static let defaultUndoWindow: Duration = .seconds(4)
    /// How long a phrase waits for the on-device model before the plain search's results stay:
    /// the first answer of a cold model takes a few seconds, and a search must not hang on it.
    public static let defaultSearchParseTimeout: Duration = .seconds(6)

    public private(set) var feed = LinkFeed(kind: .inbox)
    public private(set) var isLoading = false
    public private(set) var isLoadingMore = false
    /// The last thing that failed in the feed or in an action on a link, for a line over the
    /// list. Cleared by the next success.
    public private(set) var failure: LinksFailure?
    /// The next page failed to load: the list offers Try again where the page would be.
    public private(set) var loadMoreFailed = false

    /// The spaces that hold links, for the Inbox's filter; empty until they load.
    public private(set) var spaces: [SpaceSummary] = []
    /// Every device of the person, for "saved from" and "Open on …"; empty until they load.
    public private(set) var devices: [Device] = []

    /// What search asks for; the search field binds to it.
    public var query = ""
    /// The hits of the last finished search, best first; `nil` before any search.
    public private(set) var searchResults: [Link]?
    public private(set) var isSearching = false
    /// The last search failed; kept apart from `failure` so neither screen shows the other's.
    public private(set) var searchFailure: LinksFailure?
    /// The query as the on-device model understood it, with its chips; `nil` for a keyword
    /// search, a phrase the model could not read, or once every chip is removed.
    public private(set) var understood: UnderstoodSearch?
    /// The phrase whose chips were all removed: the model is not asked about it again.
    private var declinedPhrase: String?

    /// The searches run lately, for Search's empty state.
    public private(set) var recentSearches: RecentSearches

    /// The short message over the screen after an action (Deleted with Undo, sent to a device,
    /// a failure). It goes by itself after `undoWindow`.
    public private(set) var notice: LinkNotice?
    /// The latest action's outcome, for a haptic; a new value each time.
    public private(set) var feedback: LinkFeedback?

    /// The links whose screen was opened, as last known: a link's screen keeps showing it when it
    /// is in no loaded feed (search hit, another space, a page not loaded).
    private var opened: [LinkID: Link] = [:]
    /// The link deleted on screen whose Undo is still offered; the api has not been asked yet.
    private var pendingDeletion: Link?
    /// Where that link was in the search results, so Undo puts it back there.
    private var pendingSearchPosition: Int?
    /// The link Undo brought back last, so its row can rise out of the well instead of popping in.
    public private(set) var restoredID: LinkID?
    /// How many links More like this shows.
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

    public init(
        service: any LinksService,
        devices: any DevicesService = SampleDevicesService(devices: []),
        undoWindow: Duration = LinksModel.defaultUndoWindow,
        recentSearches store: any RecentSearchesStore = InMemoryRecentSearchesStore(),
        searchParser: any SearchIntentParsing = NoSearchIntentParser(),
        searchParseTimeout: Duration = LinksModel.defaultSearchParseTimeout,
        now: @escaping @Sendable () -> Date = { Date() },
        calendar: Calendar = .current,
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
    }

    /// The devices a link can be sent to ("Open on …").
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

    /// Switches to `kind` in the same space and loads its first page.
    public func show(_ kind: FeedKind) async {
        guard kind != feed.kind else {
            return
        }
        feed = LinkFeed(kind: kind, space: feed.space)
        await reload()
    }

    /// Keeps the feed to `space` (`nil`: every space) and loads its first page.
    public func show(space: SpaceName?) async {
        guard space != feed.space else {
            return
        }
        feed = LinkFeed(kind: feed.kind, space: space)
        await reload()
    }

    /// Loads the first page of the current feed again (pull to refresh, the app coming back),
    /// and the spaces and devices with it.
    public func reload() async {
        let kind = feed.kind
        let space = feed.space
        isLoading = true
        defer { isLoading = false }
        async let extras: Void = loadSpacesAndDevices()
        do {
            let page = try await service.feedPage(kind, space: space, cursor: nil)
            // The person may have switched feeds while this page was on its way.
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

    /// Loads the next page, once, when the last row comes on screen.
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

    /// The spaces and the devices change rarely, and a screen still works without them, so a
    /// failure here only leaves the last ones in place.
    private func loadSpacesAndDevices() async {
        if let loaded = try? await service.spaces() {
            spaces = loaded
        }
        if let loaded = try? await devicesService.devices() {
            devices = loaded
        }
    }

    // MARK: A link's screen

    /// The link as this iPhone knows it now, from wherever it is loaded.
    public func link(_ id: LinkID) -> Link? {
        if let link = feed.link(id) {
            return link
        }
        if let link = searchResults?.first(where: { $0.id == id }) {
            return link
        }
        return opened[id]
    }

    /// The person opened `link`'s screen: it shows what the row had at once, then the link as
    /// stored (`GET /links/:id`), and the devices for "saved from" if they are not loaded yet.
    public func openDetails(_ link: Link) async {
        if opened[link.id] == nil {
            opened[link.id] = link
        }
        if devices.isEmpty, let loaded = try? await devicesService.devices() {
            devices = loaded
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

    /// Done, or Not done on a done link. The row moves at once and comes back if the api says no.
    public func toggleDone(_ link: Link) async {
        let status = LinkStatusChange.toggledDone(link)
        let saved = await setStatus(status, of: link)
        if saved {
            signal(.success)
        }
    }

    /// The person opened `link`: a new link becomes seen.
    public func markOpened(_ link: Link) async {
        guard let status = LinkStatusChange.opened(link) else {
            return
        }
        await setStatus(status, of: link)
    }

    /// Takes the link off every screen at once and offers Undo for `undoWindow`; only then is it
    /// deleted on the api. A second Delete in that time deletes the first link right away.
    public func delete(_ link: Link) async {
        await commitPendingDeletion()
        pendingSearchPosition = searchResults?.firstIndex { $0.id == link.id }
        applyDeleted(link.id)
        pendingDeletion = link
        signal(.warning)
        show(LinkNotice(message: "Deleted", systemImage: "trash", offersUndo: true))
        try? await Task.sleep(for: undoWindow)
        // Undone, or already deleted by a later Delete.
        guard pendingDeletion?.id == link.id else {
            return
        }
        await commitPendingDeletion()
    }

    /// Brings back the link Delete just took away.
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

    /// The row Undo brought back has risen; the next time it shows, it shows plainly.
    public func restoredRowShown() {
        restoredID = nil
    }

    /// Changes the title and the tags. A blank title keeps the one the link has. Answers whether
    /// the api took the change.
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

    /// Opens `link` on another device, in its space, and says it was sent.
    public func open(_ link: Link, on device: Device) async {
        do {
            try await devicesService.open(link.url, space: link.space, on: device.id)
            signal(.success)
            show(LinkNotice(message: "Opening on \(device.name)", systemImage: "arrow.up.forward"))
        } catch {
            await report(error)
        }
    }

    /// The person copied a link: say so, since the clipboard shows nothing.
    public func copied() {
        signal(.success)
        show(LinkNotice(message: "Link copied", systemImage: "doc.on.doc"))
    }

    /// Hides the notice `id`, if it is still the one shown.
    public func dismissNotice(_ id: Int) {
        guard notice?.id == id else {
            return
        }
        notice = nil
    }

    /// Answers whether the api took the change.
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

    /// Links like `link` from the person's own Stash: a search by its tags (by its title when it
    /// has none), without it, the closest first. Empty when nothing is found or the search fails;
    /// it is an extra on the link's screen, not worth an error.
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
        for link in related where self.link(link.id) == nil {
            opened[link.id] = link
        }
        return related
    }

    // MARK: Search

    /// What Search offers before anything is typed.
    public var searchSuggestions: SearchSuggestions {
        SearchSuggestions(links: feed.links)
    }

    /// Remembers `term` as a search the person ran.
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

    /// Runs the search for the current `query`. An empty query clears the results.
    ///
    /// A keyword ("sourdough") is searched at once. A phrase is searched unchanged first, so its
    /// results show while the on-device model reads it; if the model understands it (a time, a
    /// device, a space, tags), the search runs again with those filters and `understood` holds
    /// their chips. When the model is missing, slow or fails, the first results stay.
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

    /// Takes one chip off the understood query and searches again. Without a chip left, the
    /// phrase is searched unchanged and the model is not asked about it again.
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

    /// The model's reading of `text`, or `nil` when it fails or takes longer than the timeout.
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
            // A newer query replaces this one; its own search shows its hits.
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

    /// A link that changed: on this iPhone, on another device (the live stream) or found by the
    /// catch-up after a gap.
    public func apply(_ link: Link) {
        feed.apply(link)
        if opened[link.id] != nil {
            opened[link.id] = link
        }
        guard var results = searchResults else {
            return
        }
        if let index = results.firstIndex(where: { $0.id == link.id }) {
            results[index] = link
            searchResults = results
        }
    }

    public func applyDeleted(_ id: LinkID) {
        feed.remove(id)
        searchResults?.removeAll { $0.id == id }
        opened[id] = nil
    }

    /// The link events of the live stream; the others are for Open now.
    public func apply(_ event: LinkEvent) {
        switch event {
        case .linkUpdated(let update):
            apply(update.link)
        case .linkDeleted(let deletion):
            applyDeleted(deletion.id)
        case .tabsUpdated, .streamReady:
            break
        case .deviceUpdated(let update):
            apply(update.device)
        }
    }

    /// A device changed elsewhere (its mode in Settings): "Open on …" follows.
    private func apply(_ device: Device) {
        if let index = devices.firstIndex(where: { $0.id == device.id }) {
            devices[index] = device
        } else {
            devices.append(device)
        }
    }

    /// A failure of the feed: the list says it in place.
    private func handle(_ error: LinksFailure) async {
        failure = error
        if error == .unauthorized {
            await onUnauthorized()
        }
    }

    /// A failure of an action the person took: a haptic and a notice over the screen, which may
    /// be a link's screen with no list behind it.
    private func report(_ error: LinksFailure) async {
        signal(.failure)
        show(LinkNotice(message: error.message, systemImage: "exclamationmark.triangle"))
        await handle(error)
    }

    private func signal(_ kind: LinkFeedback.Kind) {
        feedbackCount += 1
        feedback = LinkFeedback(id: feedbackCount, kind: kind)
    }

    /// Shows `notice` and takes it away after `undoWindow`, unless another took its place.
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
