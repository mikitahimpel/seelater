import Foundation

/// What can be told of a search phrase without a model.
enum SearchPhrase {
    /// Up to this many words with no cue is a keyword search: "sourdough", "garden cities".
    static let keywordWordLimit = 2

    /// Words that name a time. English whole words, Russian stems.
    static let periodCues: [String] = [
        "today", "yesterday", "week", "weeks", "month", "months", "year", "years", "last", "ago",
        "recent", "recently", "past", "сегодня", "вчера", "недел", "месяц", "год", "назад", "прошл",
        "недавн",
    ]

    /// Words that name where a link was saved from.
    static let deviceCues: [String] = [
        "mac", "macbook", "imac", "iphone", "phone", "ipad", "laptop", "desktop", "computer",
        "browser", "мак", "айфон", "телефон", "ноут", "комп", "браузер",
    ]

    /// Words that name a state of a link.
    static let statusCues: [String] = [
        "done", "finished", "unread", "unopened", "new", "tagged", "прочит", "непрочит", "нов",
    ]

    /// Whether the phrase is worth asking the model about: more than a couple of words, or one
    /// of the cues. A plain keyword search skips the model and runs at once.
    static func needsModel(_ phrase: String) -> Bool {
        let words = words(in: phrase)
        if words.count > keywordWordLimit {
            return true
        }
        let cues = periodCues + deviceCues + statusCues
        return words.contains { word in cues.contains { isCue(word, $0) } }
    }

    /// Whether the phrase has a word that names a time.
    static func namesAPeriod(_ phrase: String) -> Bool {
        words(in: phrase).contains { word in periodCues.contains { isCue(word, $0) } }
    }

    /// Whether the phrase has `name` in it, ignoring case and accents.
    static func mentions(_ phrase: String, _ name: String) -> Bool {
        let wanted = fold(name)
        return !wanted.isEmpty && fold(phrase).contains(wanted)
    }

    /// An English cue is a whole word ("new" is not "newsletter"); a Russian one is a stem.
    static func isCue(_ word: String, _ cue: String) -> Bool {
        cue.allSatisfy(\.isASCII) ? word == cue : word.hasPrefix(cue)
    }

    static func words(in phrase: String) -> [String] {
        fold(phrase).split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }

    static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }
}
