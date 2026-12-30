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
    /// A cover shows the icon at 55% of a 76 pt tile, about 125 px at 3x; anything this size or
    /// larger ends the search, a smaller one is kept only until a larger one turns up.
    static let sharpPixelSize = 96
    static let missLifetime: TimeInterval = 86_400
    static let maxConcurrentFetches = 6
    private static let timeout: TimeInterval = 8
    private static let cacheFolder = "site-icons-v2"
    private static let retiredCacheFolders = ["site-icons"]

    public static let shared: SiteIconLoader = {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
        for retired in retiredCacheFolders {
            if let folder = caches?.appending(path: retired, directoryHint: .isDirectory) {
                try? FileManager.default.removeItem(at: folder)
            }
        }
        return SiteIconLoader(
            cacheDirectory: caches?.appending(path: cacheFolder, directoryHint: .isDirectory)
        )
    }()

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
        let task = Task { await self.resolve(key: key, origin: origin, reportedIcon: reportedIcon) }
        inFlight[key] = task
        let image = await task.value
        inFlight[key] = nil
        return image
    }

    private func resolve(key: String, origin: Origin, reportedIcon: String?) async -> CGImage? {
        if let cached = readDisk(key) {
            memory[key] = cached
            return cached
        }
        if let missedAt = readMiss(key), now().timeIntervalSince(missedAt) < Self.missLifetime {
            misses[key] = missedAt
            return nil
        }
        guard let image = await search(origin: origin, reportedIcon: reportedIcon) else {
            misses[key] = now()
            writeMiss(key)
            return nil
        }
        memory[key] = image
        writeDisk(image, key: key)
        return image
    }

    private func search(origin: Origin, reportedIcon: String?) async -> CGImage? {
        var best: CGImage?
        for step in Self.SearchStep.allCases {
            for candidate in await candidates(step, origin: origin, reportedIcon: reportedIcon) {
                guard let image = await load(candidate) else {
                    continue
                }
                best = Self.larger(best, image)
                if Self.isSharp(image) {
                    return image
                }
            }
        }
        return best
    }

    enum SearchStep: CaseIterable {
        case touchIcon
        case declared
        case favicon
        case reported
    }

    private func candidates(
        _ step: SearchStep, origin: Origin, reportedIcon: String?
    ) async -> [URL] {
        switch step {
        case .touchIcon:
            return [origin.url(path: "/apple-touch-icon.png")].compactMap { $0 }
        case .declared:
            return await declaredIcons(origin: origin)
        case .favicon:
            return [origin.url(path: "/favicon.ico")].compactMap { $0 }
        case .reported:
            return reportedIcon.flatMap { URL(string: $0) }.map { [$0] } ?? []
        }
    }

    private func declaredIcons(origin: Origin) async -> [URL] {
        guard let home = origin.url(path: "/") else {
            return []
        }
        await acquireSlot()
        let file = await fetch(home)
        releaseSlot()
        guard let file, (200..<300).contains(file.statusCode) else {
            return []
        }
        let skipped = Set(["/apple-touch-icon.png", "/favicon.ico"].compactMap(origin.url(path:)))
        return DeclaredIcons.urls(in: file.data, page: home).filter { !skipped.contains($0) }
    }

    static func isSharp(_ image: CGImage) -> Bool {
        min(image.width, image.height) >= sharpPixelSize
    }

    static func larger(_ current: CGImage?, _ found: CGImage) -> CGImage {
        guard let current, current.width >= found.width else {
            return found
        }
        return current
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

        func url(path: String) -> URL? {
            URL(string: "\(scheme)://\(host)\(path)")
        }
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

    static func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        return CGImageSourceCreateThumbnailAtIndex(
            source, largestFrame(in: source), options as CFDictionary
        )
    }

    /// An .ico holds several sizes in any order; the first is often the 16 px one.
    static func largestFrame(in source: CGImageSource) -> Int {
        let count = CGImageSourceGetCount(source)
        let widths = (0..<count).map { index in
            let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil)
                as? [CFString: Any]
            return properties?[kCGImagePropertyPixelWidth] as? Int ?? 0
        }
        return widths.indices.max { widths[$0] < widths[$1] } ?? 0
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
