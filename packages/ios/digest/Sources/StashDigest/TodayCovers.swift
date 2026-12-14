import Foundation
import StashAPI

/// The picks' pictures as small JPEG files next to the snapshot, one per link, so the widget can
/// draw them without the network. A pick without a picture, or whose picture can't be fetched,
/// has no file, and the widget draws its abstract cover.
public struct TodayCovers: Sendable {
    /// The folder inside the snapshot's folder.
    static let folderName = "covers"
    /// The longer side of a saved picture, in pixels: a medium widget's cover at 3x, no more,
    /// because a widget has little memory.
    public static let maxPixelSize = 480

    let folder: URL

    /// `directory` is the snapshot's folder (`TodayStore`'s).
    public init(directory: URL) {
        self.folder = directory.appending(path: Self.folderName)
    }

    /// The saved picture of the link, if there is one.
    public func file(for id: LinkID) -> URL? {
        let file = fileURL(id)
        return FileManager.default.fileExists(atPath: file.path()) ? file : nil
    }

    /// Saves the picture of each pick that has one and lacks a file, and removes the files of
    /// links that are no longer picked. `fetch` turns a picture's URL into JPEG data.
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

    /// Removes every picture, as signing out does.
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

    /// A file name from the link's id, with anything that isn't safe in a name replaced.
    private func fileURL(_ id: LinkID) -> URL {
        let safe = id.rawValue.map { $0.isLetter || $0.isNumber || $0 == "-" ? $0 : "_" }
        return folder.appending(path: String(safe) + ".jpg")
    }
}
