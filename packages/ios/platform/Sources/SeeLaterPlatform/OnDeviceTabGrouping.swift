import Foundation
#if canImport(FoundationModels)
import FoundationModels

public struct OnDeviceTabGrouping: TabGrouping {
    static let batchSize = 30
    static let maxTitleLength = 70
    static let maxGroupsPerBatch = 6

    public init() {}

    public var isAvailable: Bool {
        get async {
            let model = SystemLanguageModel.default
            guard case .available = model.availability else {
                return false
            }
            let language = Locale.current.language.languageCode
            return model.supportedLanguages.contains { $0.languageCode == language }
        }
    }

    public func group(
        _ tabs: [TabDescription],
        existingNames: [String]
    ) async throws -> [TabGroupSuggestion] {
        guard await isAvailable else {
            throw TabGroupingError.unavailable
        }
        var names = existingNames
        var suggestions: [TabGroupSuggestion] = []
        for batch in Self.batches(of: tabs) {
            let answer = try await ask(batch, existingNames: names)
            suggestions.append(contentsOf: answer)
            names = Self.merged(names, answer.map(\.name))
        }
        return Self.combine(suggestions)
    }

    static func batches(of tabs: [TabDescription]) -> [[TabDescription]] {
        stride(from: 0, to: tabs.count, by: batchSize).map { start in
            Array(tabs[start..<min(start + batchSize, tabs.count)])
        }
    }

    static func combine(_ suggestions: [TabGroupSuggestion]) -> [TabGroupSuggestion] {
        var order: [String] = []
        var byName: [String: [String]] = [:]
        for suggestion in suggestions {
            let key = suggestion.name.lowercased()
            if byName[key] == nil {
                order.append(suggestion.name)
            }
            byName[key, default: []].append(contentsOf: suggestion.tabIDs)
        }
        return order.map { TabGroupSuggestion(name: $0, tabIDs: byName[$0.lowercased()] ?? []) }
    }

    private static func merged(_ names: [String], _ more: [String]) -> [String] {
        var result = names
        for name in more where !result.contains(where: { $0.lowercased() == name.lowercased() }) {
            result.append(name)
        }
        return result
    }

    private func ask(
        _ batch: [TabDescription],
        existingNames: [String]
    ) async throws -> [TabGroupSuggestion] {
        let session = LanguageModelSession(instructions: Self.instructions(existingNames))
        do {
            let response = try await session.respond(
                to: Self.prompt(batch),
                generating: TabTopics.self
            )
            return Self.suggestions(from: response.content, batch: batch)
        } catch {
            throw TabGroupingError.modelFailed(String(describing: error))
        }
    }

    static func instructions(_ existingNames: [String]) -> String {
        var text = """
            You sort a person's open browser tabs into topic groups. Each tab line is \
            "number. title (site)". Put every tab in exactly one group. Make at most \
            \(maxGroupsPerBatch) groups. A group name is two to four words naming what the tabs \
            have in common (a shop's orders, a kind of job search, a project). Write each name in \
            the language most of its tabs' titles use (Russian, Polish or English); when mixed, \
            use English.
            """
        if !existingNames.isEmpty {
            text += "\nThese groups already exist; reuse one exactly when a tab fits it: "
            text += existingNames.joined(separator: "; ") + "."
        }
        return text
    }

    static func prompt(_ batch: [TabDescription]) -> String {
        batch.enumerated().map { index, tab in
            "\(index + 1). \(tab.title.prefix(maxTitleLength)) (\(tab.host))"
        }.joined(separator: "\n")
    }

    static func suggestions(from content: TabTopics, batch: [TabDescription]) -> [TabGroupSuggestion] {
        var placed: Set<Int> = []
        var result: [TabGroupSuggestion] = []
        for topic in content.groups {
            let name = topic.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let numbers = topic.tabNumbers.filter { number in
                number >= 1 && number <= batch.count && placed.insert(number).inserted
            }
            guard !name.isEmpty, !numbers.isEmpty else {
                continue
            }
            result.append(
                TabGroupSuggestion(name: name, tabIDs: numbers.map { batch[$0 - 1].id })
            )
        }
        return result
    }

    @Generable
    struct TabTopics {
        @Guide(description: "The topic groups, each with its tabs")
        var groups: [Topic]
    }

    @Generable
    struct Topic {
        @Guide(description: "Short topic name, two to four words")
        var name: String
        @Guide(description: "The numbers of the tabs in this group")
        var tabNumbers: [Int]
    }
}
#endif
