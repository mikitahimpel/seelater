import CoreGraphics
import Foundation
import ImageIO

public actor SiteIconLoader {
    public typealias Fetch = @Sendable (URL) async -> FetchedFile?

    public struct FetchedFile: Sendable {
        public let data: Data
        public let statusCode: Int

        public init(data: Data, statusCode: Int) {
            self.data = data
            self.statusCode = statusCode
        }
    }

    static let maxPixelSize = 256
    static let missLifetime: TimeInterval = 86_400
    static let maxConcurrentFetches = 6
    private static let timeout: TimeInterval = 8

    public static let shared = SiteIconLoader(
        cacheDirectory: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appending(path: "site-icons", directoryHint: .isDirectory)
    )

    private let fetch: Fetch
    private let cacheDirectory: URL?
    private let now: @Sendable () -> Date
    private var memory: [String: CGImage] = [:]
    private var misses: [String: Date] = [:]
    private var inFlight: [String: Task<CGImage?, Never>] = [:]
    private var running = 0
    private var waiting: [CheckedContinuation<Void, Never>] = []

    public init(
        cacheDirectory: URL?,
        fetch: @escaping Fetch = SiteIconLoader.liveFetch,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.cacheDirectory = cacheDirectory
        self.fetch = fetch
        self.now = now
    }

    public func icon(forPage pageURL: String, reportedIcon: String? = nil) async -> CGImage? {
        guard let origin = Self.origin(of: pageURL) else {
            return nil
        }
        let key = origin.host
        if let image = memory[key] {
            return image
        }
        if let missedAt = misses[key], now().timeIntervalSince(missedAt) < Self.missLifetime {
            return nil
        }
        if let task = inFlight[key] {
            return await task.value
        }
        let candidates = Self.candidates(origin: origin, reportedIcon: reportedIcon)
        let task = Task { await self.resolve(key: key, candidates: candidates) }
        inFlight[key] = task
        let image = await task.value
        inFlight[key] = nil
        return image
    }

    private func resolve(key: String, candidates: [URL]) async -> CGImage? {
        if let cached = readDisk(key) {
            memory[key] = cached
            return cached
        }
        if let missedAt = readMiss(key), now().timeIntervalSince(missedAt) < Self.missLifetime {
            misses[key] = missedAt
            return nil
        }
        for candidate in candidates {
            if let image = await load(candidate) {
                memory[key] = image
                writeDisk(image, key: key)
                return image
            }
        }
        misses[key] = now()
        writeMiss(key)
        return nil
    }

    private func load(_ url: URL) async -> CGImage? {
        await acquireSlot()
        let file = await fetch(url)
        releaseSlot()
        guard let file, (200..<300).contains(file.statusCode) else {
            return nil
        }
        return Self.decode(file.data)
    }

    private func acquireSlot() async {
        if running < Self.maxConcurrentFetches {
            running += 1
            return
        }
        await withCheckedContinuation { waiting.append($0) }
    }

    private func releaseSlot() {
        if waiting.isEmpty {
            running -= 1
        } else {
            waiting.removeFirst().resume()
        }
    }

    struct Origin {
        let scheme: String
        let host: String
    }

    static func origin(of pageURL: String) -> Origin? {
        guard let url = URL(string: pageURL),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http",
              let host = url.host()?.lowercased(),
              !host.isEmpty
        else {
            return nil
        }
        return Origin(scheme: scheme, host: host)
    }

    static func candidates(origin: Origin, reportedIcon: String?) -> [URL] {
        let base = "\(origin.scheme)://\(origin.host)"
        let own = ["/apple-touch-icon.png", "/favicon.ico"].compactMap { URL(string: base + $0) }
        let reported = reportedIcon.flatMap { URL(string: $0) }
        guard let reported, !own.contains(reported) else {
            return own
        }
        return own + [reported]
    }

    static func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    private func file(_ key: String, ext: String) -> URL? {
        cacheDirectory?.appending(path: "\(key).\(ext)")
    }

    private func readDisk(_ key: String) -> CGImage? {
        guard let url = file(key, ext: "png"), let data = try? Data(contentsOf: url) else {
            return nil
        }
        return Self.decode(data)
    }

    private func writeDisk(_ image: CGImage, key: String) {
        guard let directory = cacheDirectory, let url = file(key, ext: "png") else {
            return
        }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            output, "public.png" as CFString, 1, nil
        ) else {
            return
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else {
            return
        }
        try? (output as Data).write(to: url, options: .atomic)
    }

    private func readMiss(_ key: String) -> Date? {
        guard let url = file(key, ext: "miss"),
              let attributes = try? FileManager.default.attributesOfItem(atPath: url.path()),
              let date = attributes[.modificationDate] as? Date
        else {
            return nil
        }
        return date
    }

    private func writeMiss(_ key: String) {
        guard let directory = cacheDirectory, let url = file(key, ext: "miss") else {
            return
        }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? Data().write(to: url, options: .atomic)
    }

    public static let liveFetch: Fetch = { url in
        var request = URLRequest(url: url)
        request.timeoutInterval = timeout
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse
        else {
            return nil
        }
        return FetchedFile(data: data, statusCode: http.statusCode)
    }
}
