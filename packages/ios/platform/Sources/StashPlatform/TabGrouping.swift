import Foundation

/// What the on-device model sees of one tab: no url path, no account, only enough to name a topic.
public struct TabDescription: Sendable, Hashable {
    public let id: String
    public let title: String
    public let host: String

    public init(id: String, title: String, host: String) {
        self.id = id
        self.title = title
        self.host = host
    }
}

/// One group the model made: a short name and the tabs that belong under it.
public struct TabGroupSuggestion: Sendable, Hashable {
    public let name: String
    public let tabIDs: [String]

    public init(name: String, tabIDs: [String]) {
        self.name = name
        self.tabIDs = tabIDs
    }
}

/// Names topics for a set of tabs. `OnDeviceTabGrouping` asks Apple's on-device model; tests and
/// previews use `FakeTabGrouping`. A device without the model reports `isAvailable == false`, and
/// the screen groups by site instead.
public protocol TabGrouping: Sendable {
    /// Whether the model can run now: Apple Intelligence on, the model downloaded, and a language
    /// it supports.
    var isAvailable: Bool { get async }

    /// Groups `tabs` by topic. `existingNames` are the groups already on screen: a tab that fits
    /// one takes its name, so a later batch does not invent a twin ("Parcels" and "Deliveries").
    /// Every tab id appears in at most one suggestion.
    func group(
        _ tabs: [TabDescription],
        existingNames: [String]
    ) async throws -> [TabGroupSuggestion]
}

/// A device that can't group: the screen's fallback by site runs instead.
public struct UnavailableTabGrouping: TabGrouping {
    public init() {}

    public var isAvailable: Bool { false }

    public func group(
        _ tabs: [TabDescription],
        existingNames: [String]
    ) async throws -> [TabGroupSuggestion] {
        throw TabGroupingError.unavailable
    }
}

/// A `TabGrouping` that answers from a script, for tests, previews and the demo launch.
public actor FakeTabGrouping: TabGrouping {
    public typealias Script = @Sendable ([TabDescription]) -> [TabGroupSuggestion]

    private let script: Script
    private let available: Bool
    private let delay: Duration
    private var failing = false
    public private(set) var requests: [[TabDescription]] = []

    public init(
        available: Bool = true,
        delay: Duration = .zero,
        script: @escaping Script
    ) {
        self.available = available
        self.delay = delay
        self.script = script
    }

    public nonisolated var isAvailable: Bool { available }

    public func failNext() {
        failing = true
    }

    public func group(
        _ tabs: [TabDescription],
        existingNames: [String]
    ) async throws -> [TabGroupSuggestion] {
        requests.append(tabs)
        if delay > .zero {
            try await Task.sleep(for: delay)
        }
        if failing {
            failing = false
            throw TabGroupingError.modelFailed("scripted failure")
        }
        return script(tabs)
    }
}

public enum TabGroupingError: Error, Sendable, Equatable {
    case unavailable
    case modelFailed(String)
}
