import Foundation

public struct TodayStore: Sendable {
    public static let folderName = "today"
    static let fileName = "today.json"

    let file: URL

    public init(directory: URL) {
        self.file = directory.appending(path: Self.fileName)
    }

    public func load() -> Today? {
        guard let data = try? Data(contentsOf: file) else {
            return nil
        }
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
