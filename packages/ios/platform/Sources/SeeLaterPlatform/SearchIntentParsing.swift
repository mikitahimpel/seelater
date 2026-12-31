import Foundation

public struct SearchIntent: Sendable, Equatable {
    public enum Status: Sendable, Equatable {
        case any
        case new
        case done
    }

    public var topic: String?
    public var period: SearchPeriod?
    public var device: String?
    public var space: String?
    public var tags: [String]
    public var status: Status

    public init(
        topic: String? = nil,
        period: SearchPeriod? = nil,
        device: String? = nil,
        space: String? = nil,
        tags: [String] = [],
        status: Status = .any
    ) {
        self.topic = topic
        self.period = period
        self.device = device
        self.space = space
        self.tags = tags
        self.status = status
    }
}

public struct SearchIntentContext: Sendable, Equatable {
    public var now: Date
    public var calendar: Calendar
    public var deviceNames: [String]
    public var spaceNames: [String]
    public var tags: [String]

    public init(
        now: Date = AppClock.now,
        calendar: Calendar = .current,
        deviceNames: [String] = [],
        spaceNames: [String] = [],
        tags: [String] = []
    ) {
        self.now = now
        self.calendar = calendar
        self.deviceNames = deviceNames
        self.spaceNames = spaceNames
        self.tags = tags
    }
}

public enum SearchIntentFailure: Error, Sendable, Equatable {
    case unavailable
    case failed
}

public protocol SearchIntentParsing: Sendable {
    var isAvailable: Bool { get }

    func parse(_ phrase: String, context: SearchIntentContext) async throws(SearchIntentFailure)
        -> SearchIntent
}

public struct NoSearchIntentParser: SearchIntentParsing {
    public init() {}

    public var isAvailable: Bool { false }

    public func parse(_ phrase: String, context: SearchIntentContext) async throws(SearchIntentFailure)
        -> SearchIntent
    {
        throw .unavailable
    }
}

public actor FakeSearchIntentParser: SearchIntentParsing {
    public nonisolated let isAvailable: Bool
    private let result: Result<SearchIntent, SearchIntentFailure>
    private let delay: Duration
    public private(set) var phrases: [String] = []
    public private(set) var contexts: [SearchIntentContext] = []

    public init(
        _ result: Result<SearchIntent, SearchIntentFailure>,
        delay: Duration = .zero,
        isAvailable: Bool = true
    ) {
        self.result = result
        self.delay = delay
        self.isAvailable = isAvailable
    }

    public func parse(_ phrase: String, context: SearchIntentContext) async throws(SearchIntentFailure)
        -> SearchIntent
    {
        phrases.append(phrase)
        contexts.append(context)
        if delay > .zero {
            try? await Task.sleep(for: delay)
        }
        return try result.get()
    }
}
