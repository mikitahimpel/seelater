import CoreGraphics
import Foundation

final class CoverPictureCache: @unchecked Sendable {
    static let shared = CoverPictureCache()

    enum Resolution {
        case picture(CoverPicture)
        case none
        case unknown
    }

    private static let defaultCountLimit = 150
    /// Decoded pictures are 4 bytes a pixel and up to 2400 px wide, so the count alone lets the
    /// cache grow past a gigabyte over a long session; the byte budget is what evicts.
    static let defaultByteLimit = 96 * 1024 * 1024

    private final class Entry {
        let picture: CoverPicture?

        init(picture: CoverPicture?) {
            self.picture = picture
        }
    }

    private let entries = NSCache<NSURL, Entry>()
    private let fetch: @Sendable (URL) async -> CoverPicture.Fetched

    init(
        countLimit: Int = defaultCountLimit,
        byteLimit: Int = defaultByteLimit,
        fetch: @escaping @Sendable (URL) async -> CoverPicture.Fetched = {
            await CoverPicture.fetch($0)
        }
    ) {
        self.fetch = fetch
        entries.countLimit = countLimit
        entries.totalCostLimit = byteLimit
    }

    func resolution(for urls: [URL]) -> Resolution {
        for url in urls {
            guard let entry = entries.object(forKey: url as NSURL) else {
                return .unknown
            }
            if let picture = entry.picture {
                return .picture(picture)
            }
        }
        return .none
    }

    func picture(for urls: [URL]) async -> CoverPicture? {
        for url in urls {
            if let known = entries.object(forKey: url as NSURL) {
                if let picture = known.picture {
                    return picture
                }
                continue
            }
            switch await fetch(url) {
            case .picture(let picture):
                entries.setObject(
                    Entry(picture: picture), forKey: url as NSURL, cost: picture.decodedBytes
                )
                return picture
            case .rejected:
                entries.setObject(Entry(picture: nil), forKey: url as NSURL)
            case .unreachable:
                break
            }
        }
        return nil
    }
}

final class SiteIconCache: @unchecked Sendable {
    static let shared = SiteIconCache()

    private final class Entry {
        let icon: CGImage

        init(icon: CGImage) {
            self.icon = icon
        }
    }

    private let entries = NSCache<NSString, Entry>()

    init(countLimit: Int = 200) {
        entries.countLimit = countLimit
    }

    func icon(forPage page: String) -> CGImage? {
        entries.object(forKey: page as NSString)?.icon
    }

    func store(_ icon: CGImage, forPage page: String) {
        entries.setObject(Entry(icon: icon), forKey: page as NSString)
    }
}
