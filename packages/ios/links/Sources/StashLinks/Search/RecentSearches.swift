import Foundation

/// The last searches the person ran, newest first, kept on this iPhone only.
public struct RecentSearches: Sendable, Equatable {
    /// How many terms Search offers again: one calm row, not a history.
    public static let limit = 6

    public private(set) var terms: [String]

    public init(terms: [String] = []) {
        self.terms = Array(terms.prefix(Self.limit))
    }

    /// `term` first. A term already held moves up instead of repeating (ignoring case), and the
    /// oldest one leaves past `limit`. Blank text is not a search.
    public mutating func add(_ term: String) {
        let text = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            return
        }
        terms.removeAll { $0.caseInsensitiveCompare(text) == .orderedSame }
        terms.insert(text, at: 0)
        terms = Array(terms.prefix(Self.limit))
    }

    public mutating func clear() {
        terms = []
    }
}

/// Where recent searches live between launches.
public protocol RecentSearchesStore: Sendable {
    func load() -> RecentSearches
    func save(_ searches: RecentSearches)
}

/// The app's store: the standard defaults, a key of its own.
public struct DefaultsRecentSearchesStore: RecentSearchesStore {
    private static let key = "search.recent"

    public init() {}

    public func load() -> RecentSearches {
        RecentSearches(terms: UserDefaults.standard.stringArray(forKey: Self.key) ?? [])
    }

    public func save(_ searches: RecentSearches) {
        UserDefaults.standard.set(searches.terms, forKey: Self.key)
    }
}

/// Recent searches held in memory: for tests, previews and the demo launch, which seeds a few.
public final class InMemoryRecentSearchesStore: RecentSearchesStore, @unchecked Sendable {
    private let lock = NSLock()
    private var searches: RecentSearches

    public init(_ terms: [String] = []) {
        searches = RecentSearches(terms: terms)
    }

    public func load() -> RecentSearches {
        lock.withLock { searches }
    }

    public func save(_ searches: RecentSearches) {
        lock.withLock { self.searches = searches }
    }
}
