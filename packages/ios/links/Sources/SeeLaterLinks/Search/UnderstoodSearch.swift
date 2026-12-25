import Foundation
import SeeLaterAPI
import SeeLaterPlatform

public struct UnderstoodSearch: Sendable, Equatable {
    public enum Part: Sendable, Hashable {
        case topic
        case period
        case device
        case space
        case tag(String)
        case status
    }

    public struct Chip: Sendable, Hashable, Identifiable {
        public let part: Part
        public let title: String
        public var id: Part { part }
    }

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

    private var hasFilters: Bool {
        period != nil || device != nil || space != nil || !tags.isEmpty || status != nil
    }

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

    private static func period(_ period: SearchPeriod?, phrase: String, context: Context)
        -> Period?
    {
        guard let period, SearchPhrase.namesAPeriod(phrase) else {
            return nil
        }
        let interval = period.interval(now: context.now, calendar: context.calendar)
        return Period(from: interval.from, until: interval.until, title: period.title)
    }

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
        case .chromium: ["browser", "chrome", "edge", "brave", "chromium", "браузер"]
        case .unknown: []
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
