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

public struct SiteIcon: @unchecked Sendable {
    public let image: CGImage
    /// The icon's own flat edge when it is opaque to the border, so the cover around it reads as
    /// the icon's ground; nil for a shaped or transparent icon.
    let backdrop: CGColor?
    let isOpaqueToTheEdge: Bool
    /// A dark mark on a clear ground (GitHub's cat) vanishes on a dark row without a plate.
    let isDarkMarkOnClear: Bool

    public init(image: CGImage) {
        self.image = image
        isOpaqueToTheEdge = SiteIconBackdrop.isOpaqueToTheEdge(image)
        backdrop = isOpaqueToTheEdge ? FlatEdge.colour(of: image) : nil
        isDarkMarkOnClear = !isOpaqueToTheEdge && SiteIconBackdrop.isDarkMark(image)
    }
}

enum SiteIconBackdrop {
    private static let sampleSide = 32
    private static let opaqueAlpha: UInt8 = 250
    private static let markAlpha: UInt8 = 128
    /// Mean luminance of the mark's pixels, 0 to 255, under which it reads as black ink: black
    /// and near-black marks, not mid greys or colours that hold up on a dark row.
    static let darkMarkLuminance = 64.0

    static func isDarkMark(_ icon: CGImage) -> Bool {
        let side = sampleSide
        guard let bytes = FlatEdge.rgbaSample(of: icon, side: side) else {
            return false
        }
        var total = 0.0
        var count = 0
        for index in stride(from: 0, to: bytes.count, by: 4) where bytes[index + 3] >= markAlpha {
            let alpha = Double(bytes[index + 3]) / 255
            let red = Double(bytes[index]) / alpha
            let green = Double(bytes[index + 1]) / alpha
            let blue = Double(bytes[index + 2]) / alpha
            total += 0.2126 * red + 0.7152 * green + 0.0722 * blue
            count += 1
        }
        guard count > 0 else {
            return false
        }
        return total / Double(count) < darkMarkLuminance
    }

    static func isOpaqueToTheEdge(_ icon: CGImage) -> Bool {
        let side = sampleSide
        guard let bytes = FlatEdge.rgbaSample(of: icon, side: side) else {
            return false
        }
        let last = side - 1
        let border = (0..<side).flatMap { index in
            [(index, 0), (index, last), (0, index), (last, index)]
        }
        return border.allSatisfy { x, y in bytes[(y * side + x) * 4 + 3] >= opaqueAlpha }
    }
}

final class SiteIconCache: @unchecked Sendable {
    static let shared = SiteIconCache()

    enum Lookup {
        case icon(SiteIcon)
        case none
        case unknown
    }

    private final class Entry {
        let icon: SiteIcon?

        init(icon: SiteIcon?) {
            self.icon = icon
        }
    }

    private let entries = NSCache<NSString, Entry>()

    init(countLimit: Int = 200) {
        entries.countLimit = countLimit
    }

    func lookup(forPage page: String) -> Lookup {
        guard let entry = entries.object(forKey: page as NSString) else {
            return .unknown
        }
        return entry.icon.map(Lookup.icon) ?? .none
    }

    func icon(forPage page: String) -> SiteIcon? {
        entries.object(forKey: page as NSString)?.icon
    }

    func icon(forPage page: String, from source: CoverSiteIconSource) async -> SiteIcon? {
        if case .icon(let known) = lookup(forPage: page) {
            return known
        }
        let icon = await source(page).map(SiteIcon.init(image:))
        entries.setObject(Entry(icon: icon), forKey: page as NSString)
        return icon
    }
}
