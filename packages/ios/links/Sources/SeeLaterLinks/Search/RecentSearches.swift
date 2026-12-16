import Foundation

public struct RecentSearches: Sendable, Equatable {
    public static let limit = 6

    public private(set) var terms: [String]

    public init(terms: [String] = []) {
        self.terms = Array(terms.prefix(Self.limit))
    }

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

public protocol RecentSearchesStore: Sendable {
    func load() -> RecentSearches
    func save(_ searches: RecentSearches)
}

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
