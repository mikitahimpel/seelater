import Foundation
import SeeLaterAPI

public struct TodayCovers: Sendable {
    static let folderName = "covers"
    public static let maxPixelSize = 720

    let folder: URL

    public init(directory: URL) {
        self.folder = directory.appending(path: Self.folderName)
    }

    public func file(for id: LinkID) -> URL? {
        let file = fileURL(id)
        return FileManager.default.fileExists(atPath: file.path()) ? file : nil
    }

    public func refresh(
        for picks: [TodayPick],
        fetch: @Sendable (URL) async -> Data?
    ) async {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        prune(keeping: Set(picks.map(\.id)))
        for pick in picks where file(for: pick.id) == nil {
            guard let url = pick.imageURL.flatMap(URL.init(string:)) else {
                continue
            }
            guard let data = await fetch(url) else {
                continue
            }
            try? data.write(to: fileURL(pick.id), options: .atomic)
        }
    }

    public func clear() {
        try? FileManager.default.removeItem(at: folder)
    }

    func prune(keeping ids: Set<LinkID>) {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: nil
        )) ?? []
        let kept = Set(ids.map { fileURL($0).lastPathComponent })
        for file in files where !kept.contains(file.lastPathComponent) {
            try? FileManager.default.removeItem(at: file)
        }
    }

    private func fileURL(_ id: LinkID) -> URL {
        let safe = id.rawValue.map { $0.isLetter || $0.isNumber || $0 == "-" ? $0 : "_" }
        return folder.appending(path: "\(String(safe))-\(Self.maxPixelSize).jpg")
    }
}
