import Foundation

public struct ResponseCache: Sendable {
    public static let none = ResponseCache(directory: nil)

    private let directory: URL?

    public init(directory: URL?) {
        self.directory = directory
    }

    public static func inCaches(folder: String, user: String) -> ResponseCache {
        let root = URL.cachesDirectory.appending(path: folder, directoryHint: .isDirectory)
        return ResponseCache(directory: root.appending(path: user, directoryHint: .isDirectory))
    }

    public static func clearAll(folder: String) {
        let root = URL.cachesDirectory.appending(path: folder, directoryHint: .isDirectory)
        try? FileManager.default.removeItem(at: root)
    }

    public func load<Value: Decodable>(_ type: Value.Type = Value.self, named name: String)
        -> Value?
    {
        guard let file = file(named: name), let data = try? Data(contentsOf: file) else {
            return nil
        }
        return try? SeeLaterJSON.makeDecoder().decode(type, from: data)
    }

    public func save<Value: Encodable & Sendable>(_ value: Value, named name: String) {
        guard let directory, let file = file(named: name) else {
            return
        }
        Task.detached(priority: .utility) {
            guard let data = try? SeeLaterJSON.makeEncoder().encode(value) else {
                return
            }
            try? FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )
            try? data.write(to: file, options: .atomic)
        }
    }

    private func file(named name: String) -> URL? {
        directory?.appending(path: "\(name).json")
    }
}
