import Foundation

/// What a search phrase in plain words asks for, as a model understood it. Names are the
/// person's own (a device, a space, a tag as spelled in the context the model was given); the
/// feature matches them to real ones and drops what it cannot match.
public struct SearchIntent: Sendable, Equatable {
    public enum Status: Sendable, Equatable {
        case any
        /// Not opened yet.
        case new
        case done
    }

    /// The subject words, without the date, device and filter words.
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

/// What the model is told besides the phrase, so that it picks real values.
public struct SearchIntentContext: Sendable, Equatable {
    public var now: Date
    public var calendar: Calendar
    public var deviceNames: [String]
    public var spaceNames: [String]
    /// The person's most used tags.
    public var tags: [String]

    public init(
        now: Date = Date(),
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

/// Why a phrase was not turned into an intent. Every case means the same to the feature: search
/// the phrase unchanged.
public enum SearchIntentFailure: Error, Sendable, Equatable {
    /// No model on this device, Apple Intelligence is off, or the model is still downloading.
    case unavailable
    /// The model refused the phrase, does not read its language (Russian) or could not fill the
    /// answer.
    case failed
}

/// Turns a phrase in plain words into a `SearchIntent`. The live version asks the on-device
/// model; tests use `FakeSearchIntentParser`.
public protocol SearchIntentParsing: Sendable {
    /// Whether a model is ready now. A parser that is not available is not asked.
    var isAvailable: Bool { get }

    func parse(_ phrase: String, context: SearchIntentContext) async throws(SearchIntentFailure)
        -> SearchIntent
}

/// The parser for builds and previews with no model: search runs the phrase unchanged.
public struct NoSearchIntentParser: SearchIntentParsing {
    public init() {}

    public var isAvailable: Bool { false }

    public func parse(_ phrase: String, context: SearchIntentContext) async throws(SearchIntentFailure)
        -> SearchIntent
    {
        throw .unavailable
    }
}

/// A parser that answers what a test gave it, after `delay`, and remembers the phrases.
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
