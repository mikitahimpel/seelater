import CoreGraphics
import Foundation

/// Cover pictures kept in memory once downloaded, decoded and classified, so a cover that comes
/// back on screen (a tab switch, a screen popped, a list scrolled back) draws its picture in its
/// first frame instead of showing the well and fading the picture in again.
final class CoverPictureCache: @unchecked Sendable {
    static let shared = CoverPictureCache()

    /// What the cache knows about the pictures a cover asked for.
    enum Resolution {
        /// The first of the cover's urls that has a usable picture.
        case picture(CoverPicture)
        /// Every url was tried and none has a usable picture: the well is final.
        case none
        /// Some url was never tried (or could not be reached): it has to be loaded.
        case unknown
    }

    /// More than a few screens of covers, few enough to stay small: decoded pictures are large.
    private static let defaultCountLimit = 150

    private final class Entry {
        /// `nil` when the server has no usable picture there.
        let picture: CoverPicture?

        init(picture: CoverPicture?) {
            self.picture = picture
        }
    }

    private let entries = NSCache<NSURL, Entry>()
    private let fetch: @Sendable (URL) async -> CoverPicture.Fetched

    init(
        countLimit: Int = defaultCountLimit,
        fetch: @escaping @Sendable (URL) async -> CoverPicture.Fetched = {
            await CoverPicture.fetch($0)
        }
    ) {
        self.fetch = fetch
        entries.countLimit = countLimit
    }

    /// What is known without loading anything: safe to read while a view is being made.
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

    /// The first usable picture of `urls`, from memory or the network.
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
                entries.setObject(Entry(picture: picture), forKey: url as NSURL)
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

/// Site icons kept in memory by page, for the same reason as the pictures: the thumbnail of a
/// card shows its icon in its first frame when it comes back.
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
