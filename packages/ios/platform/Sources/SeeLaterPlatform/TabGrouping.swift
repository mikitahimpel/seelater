import Foundation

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

public struct TabGroupSuggestion: Sendable, Hashable {
    public let name: String
    public let tabIDs: [String]

    public init(name: String, tabIDs: [String]) {
        self.name = name
        self.tabIDs = tabIDs
    }
}

public protocol TabGrouping: Sendable {
    var isAvailable: Bool { get async }

    func group(
        _ tabs: [TabDescription],
        existingNames: [String]
    ) async throws -> [TabGroupSuggestion]
}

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
