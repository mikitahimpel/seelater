import Foundation

#if canImport(FoundationModels)
import FoundationModels

/// `SearchIntentParsing` over Apple's on-device model (Foundation Models, iOS 26). Each phrase
/// gets its own session: a search has no memory of the one before.
public struct OnDeviceSearchIntentParser: SearchIntentParsing {
    public init() {}

    public var isAvailable: Bool {
        SystemLanguageModel.default.availability == .available
    }

    public func parse(_ phrase: String, context: SearchIntentContext) async throws(SearchIntentFailure)
        -> SearchIntent
    {
        guard isAvailable else {
            throw .unavailable
        }
        let session = LanguageModelSession(
            model: .default,
            instructions: Self.instructions(for: context)
        )
        do {
            let response = try await session.respond(
                to: phrase,
                generating: GeneratedSearchIntent.self
            )
            return response.content.intent
        } catch {
            // A phrase in a language the model does not read (Russian on a Russian iPhone) lands
            // here too. The error type changed in iOS 27 (`GenerationError` became
            // `LanguageModelError`), and the feature treats every failure alike.
            throw .failed
        }
    }

    static func instructions(for context: SearchIntentContext) -> String {
        """
        You turn a person's search phrase about the links they saved into filters.
        Their devices: \(list(context.deviceNames)).
        Their spaces: \(list(context.spaceNames)).
        Their most used tags: \(list(context.tags)).
        Fill a field only when the phrase asks for it, and leave it empty otherwise. A device,
        space or tag is one of the lists above, and only when the phrase names it. A word like
        "Mac" or "phone" names the device of that kind. The topic is only the subject words, never
        the period, a device or a filter.
        """
    }

    private static func list(_ names: [String]) -> String {
        names.isEmpty ? "none" : names.map { "\"\($0)\"" }.joined(separator: ", ")
    }
}

@Generable
private enum GeneratedStatus {
    case any
    case new
    case done
}

@Generable
private enum GeneratedPeriod {
    case none
    case today
    case yesterday
    case thisWeek
    case lastWeek
    case pastWeek
    case thisMonth
    case lastMonth
    case pastMonth
    case thisYear
    case lastYear
}

@Generable
private struct GeneratedSearchIntent {
    @Guide(description: "The subject words only. Empty when there is none.")
    var topic: String?

    @Guide(description: "When the links were saved: the period the phrase names, or none.")
    var period: GeneratedPeriod

    @Guide(description: "One device from the list. Empty when none is named.")
    var device: String?

    @Guide(description: "One space from the list. Empty when none is named.")
    var space: String?

    @Guide(description: "Tags from the list that the phrase names.", .maximumCount(3))
    var tags: [String]

    @Guide(description: "new for links not opened yet, done for finished ones, otherwise any.")
    var status: GeneratedStatus

    var intent: SearchIntent {
        SearchIntent(
            topic: Self.clean(topic),
            period: period.searchPeriod,
            device: Self.clean(device),
            space: Self.clean(space),
            tags: tags.compactMap(Self.clean),
            status: status.intentStatus
        )
    }

    /// Empty text, and the words a model uses for "nothing", are nothing.
    private static func clean(_ text: String?) -> String? {
        let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let nothing = ["", "none", "null", "n/a"]
        return nothing.contains(trimmed.lowercased()) ? nil : trimmed
    }
}

extension GeneratedStatus {
    fileprivate var intentStatus: SearchIntent.Status {
        switch self {
        case .any: .any
        case .new: .new
        case .done: .done
        }
    }
}

extension GeneratedPeriod {
    fileprivate var searchPeriod: SearchPeriod? {
        switch self {
        case .none: nil
        case .today: .today
        case .yesterday: .yesterday
        case .thisWeek: .thisWeek
        case .lastWeek: .lastWeek
        case .pastWeek: .pastWeek
        case .thisMonth: .thisMonth
        case .lastMonth: .lastMonth
        case .pastMonth: .pastMonth
        case .thisYear: .thisYear
        case .lastYear: .lastYear
        }
    }
}
#else
/// Where there is no Foundation Models, the on-device parser is the one that is never ready.
public typealias OnDeviceSearchIntentParser = NoSearchIntentParser
#endif
