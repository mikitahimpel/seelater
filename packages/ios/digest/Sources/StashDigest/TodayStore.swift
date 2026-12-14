import Foundation

/// The last `Today` the app put together, as one JSON file in a folder of the App Group. The
/// widget draws from it and the reminder counts from it, so neither needs the network or the
/// token; Today shows it while offline. Signing out removes it.
public struct TodayStore: Sendable {
    /// The App Group folder the app writes into and the widget reads from.
    public static let folderName = "today"
    static let fileName = "today.json"

    let file: URL

    /// `directory` is the App Group folder named `folderName`, or a temporary one in tests.
    public init(directory: URL) {
        self.file = directory.appending(path: Self.fileName)
    }

    /// The saved snapshot, or `nil` when there is none or it can't be read (an older format).
    public func load() -> Today? {
        guard let data = try? Data(contentsOf: file) else {
            return nil
        }
        // Dates keep their default number form: exact, unlike ISO 8601 without fractions.
        return try? JSONDecoder().decode(Today.self, from: data)
    }

    public func save(_ today: Today) throws {
        let data = try JSONEncoder().encode(today)
        try data.write(to: file, options: .atomic)
    }

    public func clear() {
        try? FileManager.default.removeItem(at: file)
    }
}
