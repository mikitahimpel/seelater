import Foundation

enum SearchPhrase {
    static let keywordWordLimit = 2

    static let periodCues: [String] = [
        "today", "yesterday", "week", "weeks", "month", "months", "year", "years", "last", "ago",
        "recent", "recently", "past", "сегодня", "вчера", "недел", "месяц", "год", "назад", "прошл",
        "недавн",
    ]

    static let deviceCues: [String] = [
        "mac", "macbook", "imac", "iphone", "phone", "ipad", "laptop", "desktop", "computer",
        "browser", "мак", "айфон", "телефон", "ноут", "комп", "браузер",
    ]

    static let statusCues: [String] = [
        "done", "finished", "unread", "unopened", "new", "tagged", "прочит", "непрочит", "нов",
    ]

    static func needsModel(_ phrase: String) -> Bool {
        let words = words(in: phrase)
        if words.count > keywordWordLimit {
            return true
        }
        let cues = periodCues + deviceCues + statusCues
        return words.contains { word in cues.contains { isCue(word, $0) } }
    }

    static func namesAPeriod(_ phrase: String) -> Bool {
        words(in: phrase).contains { word in periodCues.contains { isCue(word, $0) } }
    }

    static func mentions(_ phrase: String, _ name: String) -> Bool {
        let wanted = fold(name)
        return !wanted.isEmpty && fold(phrase).contains(wanted)
    }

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
