import Foundation
import StashAPI
import StashPlatform

/// A phrase in plain words as the model understood it, with each part tied to something real:
/// a device, a space or a tag the person has. The chips show these parts and each can be
/// removed.
public struct UnderstoodSearch: Sendable, Equatable {
    public enum Part: Sendable, Hashable {
        case topic
        case period
        case device
        case space
        case tag(String)
        case status
    }

    /// One removable chip.
    public struct Chip: Sendable, Hashable, Identifiable {
        public let part: Part
        public let title: String
        public var id: Part { part }
    }

    /// What the person typed.
    public let phrase: String
    private(set) var topic: String?
    private(set) var period: Period?
    private(set) var device: Device?
    private(set) var space: SpaceSummary?
    private(set) var tags: [String]
    private(set) var status: Status?

    struct Period: Sendable, Equatable {
        let from: Date
        let until: Date
        let title: String
    }

    enum Status: Sendable, Equatable {
        case new
        case done
    }

    /// What the model's answer is matched with: the person's own things, and when it is.
    public struct Context: Sendable {
        public var devices: [Device]
        public var spaces: [SpaceSummary]
        public var tags: [String]
        public var now: Date
        public var calendar: Calendar

        public init(
            devices: [Device], spaces: [SpaceSummary], tags: [String], now: Date, calendar: Calendar
        ) {
            self.devices = devices
            self.spaces = spaces
            self.tags = tags
            self.now = now
            self.calendar = calendar
        }
    }

    /// `nil` when the model found nothing but a topic: then the phrase is searched unchanged,
    /// which serves better than the model's rewording. A device, space or tag counts only when
    /// the phrase names it (a small model invents them), and a period only when it has a word
    /// for a time.
    public init?(intent: SearchIntent, phrase: String, context: Context) {
        self.phrase = phrase
        topic = intent.topic
        period = Self.period(intent.period, phrase: phrase, context: context)
        device = Self.device(intent.device, phrase: phrase, in: context.devices)
        space = Self.space(intent.space, phrase: phrase, in: context.spaces)
        status = switch intent.status {
        case .any: nil
        case .new: .new
        case .done: .done
        }
        let topicWords = Set(SearchPhrase.words(in: intent.topic ?? ""))
        tags = Self.tags(intent.tags, phrase: phrase, known: context.tags).filter {
            Set(SearchPhrase.words(in: $0)) != topicWords
        }
        if !hasFilters {
            return nil
        }
    }

    /// Every part but the topic.
    private var hasFilters: Bool {
        period != nil || device != nil || space != nil || !tags.isEmpty || status != nil
    }

    /// The chips, topic first.
    public var chips: [Chip] {
        var chips: [Chip] = []
        if let topic {
            chips.append(Chip(part: .topic, title: topic))
        }
        if let period {
            chips.append(Chip(part: .period, title: period.title))
        }
        if let device {
            chips.append(Chip(part: .device, title: device.name))
        }
        if let space {
            chips.append(Chip(part: .space, title: space.name))
        }
        chips += tags.map { Chip(part: .tag($0), title: $0) }
        switch status {
        case .new: chips.append(Chip(part: .status, title: "Not opened"))
        case .done: chips.append(Chip(part: .status, title: "Done"))
        case nil: break
        }
        return chips
    }

    /// What to ask the api (and check on what it answers).
    public var filters: SearchFilters {
        SearchFilters(
            text: topic,
            since: period?.from,
            until: period?.until,
            deviceID: device?.id,
            space: space?.name,
            tags: tags,
            status: status.map { $0 == .new ? .new : .done }
        )
    }

    /// Without `part`; `nil` when no chip is left, and the phrase is searched unchanged.
    public func removing(_ part: Part) -> UnderstoodSearch? {
        var rest = self
        switch part {
        case .topic: rest.topic = nil
        case .period: rest.period = nil
        case .device: rest.device = nil
        case .space: rest.space = nil
        case .tag(let name): rest.tags.removeAll { $0 == name }
        case .status: rest.status = nil
        }
        return rest.chips.isEmpty ? nil : rest
    }

    // MARK: Matching

    private static func period(_ period: SearchPeriod?, phrase: String, context: Context)
        -> Period?
    {
        guard let period, SearchPhrase.namesAPeriod(phrase) else {
            return nil
        }
        let interval = period.interval(now: context.now, calendar: context.calendar)
        return Period(from: interval.from, until: interval.until, title: period.title)
    }

    /// The device the model named, or the only one of the kind a word in the phrase names.
    private static func device(_ name: String?, phrase: String, in devices: [Device]) -> Device? {
        if let name, let match = best(name, in: devices, by: \.name) {
            let named = SearchPhrase.mentions(phrase, name) || SearchPhrase.mentions(phrase, match.name)
            if named || mentionsKind(of: match, phrase: phrase) {
                return match
            }
        }
        let byKind = devices.filter { mentionsKind(of: $0, phrase: phrase) }
        return byKind.count == 1 ? byKind.first : nil
    }

    private static func mentionsKind(of device: Device, phrase: String) -> Bool {
        let words = SearchPhrase.words(in: phrase)
        let cues: [String] = switch device.kind {
        case .macAgent: ["mac", "macbook", "imac", "мак"]
        case .ios: ["iphone", "phone", "ios", "айфон", "телефон"]
        case .zen: ["browser", "zen", "firefox", "браузер"]
        }
        return words.contains { word in cues.contains { SearchPhrase.isCue(word, $0) } }
    }

    private static func space(_ name: String?, phrase: String, in spaces: [SpaceSummary])
        -> SpaceSummary?
    {
        guard let name, let match = best(name, in: spaces, by: \.name),
            SearchPhrase.mentions(phrase, match.name)
        else {
            return nil
        }
        return match
    }

    private static func tags(_ names: [String], phrase: String, known: [String]) -> [String] {
        var found: [String] = []
        for name in names {
            guard let match = best(name, in: known, by: \.self),
                SearchPhrase.mentions(phrase, match), !found.contains(match)
            else {
                continue
            }
            found.append(match)
        }
        return found
    }

    /// The item whose name is `wanted`, ignoring case and accents, or else the first that
    /// contains it or is contained in it.
    private static func best<Item>(
        _ wanted: String, in items: [Item], by name: (Item) -> String
    ) -> Item? {
        let target = SearchPhrase.fold(wanted)
        guard !target.isEmpty else {
            return nil
        }
        if let exact = items.first(where: { SearchPhrase.fold(name($0)) == target }) {
            return exact
        }
        return items.first {
            let candidate = SearchPhrase.fold(name($0))
            return !candidate.isEmpty && (candidate.contains(target) || target.contains(candidate))
        }
    }
}
