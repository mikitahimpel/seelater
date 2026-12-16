import Foundation
import CoreVideo
import ImageIO
import SwiftUI
import Vision

/// Which pictures may be a cover.
public enum CoverPictureRules {
    /// Narrower pictures are favicons or logos, which blur when drawn across a card.
    public static let minimumPixelWidth = 200
    /// The longest side over the shortest: beyond it a banner or a strip would show only its
    /// middle slice once filled into a card.
    public static let maximumAspect = 3.0

    /// Whether a picture of this size may be a cover. Otherwise the well is drawn.
    public static func accepts(pixelWidth: Int, pixelHeight: Int) -> Bool {
        guard pixelWidth >= minimumPixelWidth, pixelHeight > 0 else {
            return false
        }
        let longest = Double(max(pixelWidth, pixelHeight))
        let shortest = Double(min(pixelWidth, pixelHeight))
        return longest / shortest <= maximumAspect
    }
}

/// A decoded cover picture, classified once: its kind, the colour of its flat edge and where its
/// subject is. `CoverLayout` decides from these how it is drawn in a frame.
struct CoverPicture: Equatable, @unchecked Sendable {
    let image: CGImage
    let kind: CoverKind
    /// The picture's background: the colour all round its edge when that is one flat colour (a
    /// GitHub card's white, a logo's background), or the commoner of a two-colour logo's colours.
    /// `nil` for a photo, whose edge varies.
    var flatEdge: CGColor?
    /// Where the eye goes first, 0…1 from the top left (`Subject`); the middle when unknown.
    var focus = CGPoint(x: 0.5, y: 0.5)

    var aspect: CGFloat {
        CGFloat(image.width) / CGFloat(image.height)
    }

    /// How a download ended.
    enum Fetched {
        case picture(CoverPicture)
        /// The server answered, but there is no usable cover (a 404, a favicon, a banner).
        case rejected
        /// No answer (offline, timed out): worth asking again later.
        case unreachable
    }

    /// Downloads and decodes `url`.
    static func fetch(_ url: URL) async -> Fetched {
        guard let (data, response) = try? await URLSession.shared.data(from: url) else {
            return .unreachable
        }
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            return .rejected
        }
        let decoded = await Task.detached(priority: .utility) { decode(data) }.value
        return decoded.map(Fetched.picture) ?? .rejected
    }

    static func decode(_ data: Data) -> CoverPicture? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let decoded = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else {
            return nil
        }
        let image = Letterbox.trimmed(decoded)
        guard CoverPictureRules.accepts(pixelWidth: image.width, pixelHeight: image.height) else {
            return nil
        }
        let edge = FlatEdge.colour(of: image)
        // A wordmark whose letters touch the edge has no flat edge, but is two colours.
        let twoTone = edge == nil ? TwoTone.colours(of: image) : nil
        let background = edge ?? twoTone?.background
        let content = background.map { ContentExtent.box(of: image, against: $0) } ?? .zero
        let kind = twoTone != nil
            ? CoverKind.logo
            : CoverKind.classify(
                hasFlatEdge: edge != nil, pixelWidth: image.width, pixelHeight: image.height,
                contentExtent: content.size
            )
        if kind == .logo {
            // A logo is drawn at a share of the frame, so its own empty margin must not count.
            let mark = ContentExtent.crop(image, to: content) ?? image
            return CoverPicture(image: mark, kind: kind, flatEdge: background)
        }
        if kind == .card {
            // A card's own wide margins (GitHub's) are cut, so the layout's one inset is the
            // only margin and the content sits at the same size whatever the picture.
            let trimmed = ContentExtent.crop(image, to: content) ?? image
            return CoverPicture(image: trimmed, kind: kind, flatEdge: edge)
        }
        let focus = kind == .photo ? Subject.focus(in: image) : nil
        return CoverPicture(
            image: image, kind: kind, flatEdge: edge, focus: focus ?? CGPoint(x: 0.5, y: 0.5)
        )
    }
}

/// A picture that is nearly all two flat colours: a logo or a wordmark, which no crop suits.
enum TwoTone {
    struct Colours {
        /// The commoner colour along the picture's edge.
        let background: CGColor
        let ink: CGColor
    }

    private static let side = 64
    /// 16 levels a channel: colours closer than this fall into one bucket.
    private static let bucketShift = 4
    /// How far (0–255, per channel) a pixel may be from one of the two colours: anti-aliasing
    /// and JPEG noise stay under it, a photo's gradients do not.
    private static let tolerance = 48.0
    /// The two colours must differ by at least this in some channel.
    private static let separation = 96.0
    /// The share of pixels that must be one of the two colours.
    private static let minimumCoverage = 0.9
    /// A second colour with less than this share is a speck, not a second colour.
    private static let minimumShare = 0.04

    static func colours(of image: CGImage) -> Colours? {
        guard let bytes = FlatEdge.rgbaSample(of: image, side: side) else {
            return nil
        }
        let buckets = Buckets(bytes: bytes, shift: bucketShift)
        guard let first = buckets.commonest(apart: nil, by: separation),
            let second = buckets.commonest(apart: first.mean, by: separation)
        else {
            return nil
        }
        let total = Double(side * side)
        let near = { (pixel: [Double]) -> Int in
            if distance(pixel, first.mean) <= tolerance {
                return 1
            }
            return distance(pixel, second.mean) <= tolerance ? 2 : 0
        }
        var shares = [0, 0, 0]
        var onEdge = [0, 0, 0]
        for y in 0..<side {
            for x in 0..<side {
                let which = near(pixel(bytes, x, y))
                shares[which] += 1
                if x == 0 || y == 0 || x == side - 1 || y == side - 1 {
                    onEdge[which] += 1
                }
            }
        }
        guard Double(shares[1] + shares[2]) / total >= minimumCoverage,
            Double(shares[1]) / total >= minimumShare, Double(shares[2]) / total >= minimumShare
        else {
            return nil
        }
        let (background, ink) = onEdge[1] >= onEdge[2]
            ? (first.mean, second.mean) : (second.mean, first.mean)
        return Colours(background: colour(background), ink: colour(ink))
    }

    private static func pixel(_ bytes: [UInt8], _ x: Int, _ y: Int) -> [Double] {
        let index = (y * side + x) * 4
        return [Double(bytes[index]), Double(bytes[index + 1]), Double(bytes[index + 2])]
    }

    private static func distance(_ a: [Double], _ b: [Double]) -> Double {
        (0..<3).map { abs(a[$0] - b[$0]) }.max() ?? 0
    }

    private static func colour(_ rgb: [Double]) -> CGColor {
        CGColor(srgbRed: rgb[0] / 255, green: rgb[1] / 255, blue: rgb[2] / 255, alpha: 1)
    }

    /// The pixels of a sample counted into coarse colour buckets.
    private struct Buckets {
        var counts: [Int]
        var sums: [[Double]]

        init(bytes: [UInt8], shift: Int) {
            let levels = 1 << (8 - shift)
            counts = [Int](repeating: 0, count: levels * levels * levels)
            sums = [[Double]](repeating: [0, 0, 0], count: counts.count)
            for index in stride(from: 0, to: bytes.count, by: 4) {
                let key = (Int(bytes[index]) >> shift) * levels * levels
                    + (Int(bytes[index + 1]) >> shift) * levels + (Int(bytes[index + 2]) >> shift)
                counts[key] += 1
                for channel in 0..<3 {
                    sums[key][channel] += Double(bytes[index + channel])
                }
            }
        }

        /// The mean colour of the fullest bucket that is at least `separation` from `other`.
        func commonest(apart other: [Double]?, by separation: Double)
            -> (mean: [Double], count: Int)?
        {
            var best: (mean: [Double], count: Int)?
            for key in counts.indices where counts[key] > 0 {
                let mean = sums[key].map { $0 / Double(counts[key]) }
                if let other, (0..<3).map({ abs(mean[$0] - other[$0]) }).max() ?? 0 < separation {
                    continue
                }
                if counts[key] > (best?.count ?? 0) {
                    best = (mean, counts[key])
                }
            }
            return best
        }
    }
}

/// Where the subject of a photo is, so a crop keeps it.
enum Subject {
    /// The longest side the picture is shrunk to for Vision: the saliency map is coarse anyway.
    private static let analysisSide = 256

    /// Saliency values below this share of the strongest are not part of the subject.
    private static let subjectThreshold: Float = 0.5

    /// The centre of mass of the strongest part of Vision's attention-based saliency map, 0…1
    /// from the top left, or `nil` when Vision finds none.
    static func focus(in image: CGImage) -> CGPoint? {
        let request = VNGenerateAttentionBasedSaliencyImageRequest()
        let handler = VNImageRequestHandler(cgImage: shrunk(image), options: [:])
        guard (try? handler.perform([request])) != nil,
            let map = request.results?.first?.pixelBuffer
        else {
            return nil
        }
        return centreOfMass(of: map)
    }

    private static func centreOfMass(of map: CVPixelBuffer) -> CGPoint? {
        CVPixelBufferLockBaseAddress(map, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(map, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(map),
            CVPixelBufferGetPixelFormatType(map) == kCVPixelFormatType_OneComponent32Float
        else {
            return nil
        }
        let width = CVPixelBufferGetWidth(map)
        let height = CVPixelBufferGetHeight(map)
        let stride = CVPixelBufferGetBytesPerRow(map) / MemoryLayout<Float>.size
        let values = base.assumingMemoryBound(to: Float.self)
        var strongest: Float = 0
        for y in 0..<height {
            for x in 0..<width {
                strongest = max(strongest, values[y * stride + x])
            }
        }
        guard strongest > 0 else {
            return nil
        }
        var total = 0.0
        var sumX = 0.0
        var sumY = 0.0
        for y in 0..<height {
            for x in 0..<width {
                let value = values[y * stride + x]
                guard value >= strongest * subjectThreshold else {
                    continue
                }
                total += Double(value)
                sumX += Double(value) * (Double(x) + 0.5)
                sumY += Double(value) * (Double(y) + 0.5)
            }
        }
        // The map's rows run from the top left, as the picture's do.
        return CGPoint(x: sumX / total / Double(width), y: sumY / total / Double(height))
    }

    private static func shrunk(_ image: CGImage) -> CGImage {
        let longest = max(image.width, image.height)
        guard longest > analysisSide else {
            return image
        }
        let scale = Double(analysisSide) / Double(longest)
        let width = max(1, Int(Double(image.width) * scale))
        let height = max(1, Int(Double(image.height) * scale))
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return image
        }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage() ?? image
    }
}

/// How much of a flat-edged picture is something other than its edge colour.
enum ContentExtent {
    private static let side = 64
    /// How far (0–255, per channel) a pixel may be from the edge colour and still be background.
    private static let tolerance = 24.0

    /// Room kept round the content when a picture is trimmed to it, as a share of the picture:
    /// its soft edge and the sample's coarseness.
    private static let markMargin = 0.03

    /// `image` cut to `box` (shares of the picture, top left origin) plus a margin, or `nil`
    /// when the box is empty.
    static func crop(_ image: CGImage, to box: CGRect) -> CGImage? {
        guard !box.isEmpty else {
            return nil
        }
        let padded = box.insetBy(dx: -markMargin, dy: -markMargin)
            .intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
        let pixels = CGRect(
            x: padded.minX * Double(image.width), y: padded.minY * Double(image.height),
            width: padded.width * Double(image.width), height: padded.height * Double(image.height)
        ).integral
        return image.cropping(to: pixels)
    }

    /// The box, as shares of the picture from its top left, round everything that is not the edge
    /// colour; `.zero` when nothing is.
    static func box(of image: CGImage, against edge: CGColor) -> CGRect {
        guard let bytes = FlatEdge.rgbaSample(of: image, side: side),
            let components = edge.components, components.count >= 3
        else {
            return .zero
        }
        let target = components.prefix(3).map { Double($0) * 255 }
        var minX = side, minY = side, maxX = -1, maxY = -1
        for y in 0..<side {
            for x in 0..<side {
                let index = (y * side + x) * 4
                let differs = (0..<3).contains {
                    abs(Double(bytes[index + $0]) - target[$0]) > tolerance
                }
                if differs {
                    minX = min(minX, x)
                    maxX = max(maxX, x)
                    minY = min(minY, y)
                    maxY = max(maxY, y)
                }
            }
        }
        guard maxX >= minX, maxY >= minY else {
            return .zero
        }
        // The sample's rows run from the bottom, as CoreGraphics draws them.
        let top = side - 1 - maxY
        return CGRect(
            x: Double(minX) / Double(side), y: Double(top) / Double(side),
            width: Double(maxX - minX + 1) / Double(side),
            height: Double(maxY - minY + 1) / Double(side)
        )
    }
}

/// Whether a picture's edge is one flat colour, and which.
enum FlatEdge {
    /// The side of the sample the edge is read on.
    private static let sampleSide = 32
    /// How far (0–255, per channel) an edge pixel may be from the edge's mean and still count as
    /// the same flat colour: JPEG noise and a soft shadow stay under it, a photo does not.
    private static let tolerance = 14.0
    /// The share of a side's pixels that must be within the tolerance.
    private static let flatShare = 0.92

    static func colour(of image: CGImage) -> CGColor? {
        let side = sampleSide
        guard let bytes = rgbaSample(of: image, side: side) else {
            return nil
        }
        // Three flat sides of the same colour are enough: a GitHub card has a strip of language
        // colours along its bottom edge.
        let flatSides = sides(bytes, side: side).compactMap(flatColour)
        guard flatSides.count >= minimumFlatSides,
            let first = flatSides.first,
            flatSides.allSatisfy({ isClose($0, first) })
        else {
            return nil
        }
        let mean = (0..<3).map { channel in
            flatSides.reduce(0.0) { $0 + $1[channel] } / Double(flatSides.count)
        }
        return CGColor(
            srgbRed: mean[0] / 255, green: mean[1] / 255, blue: mean[2] / 255, alpha: 1
        )
    }

    /// The picture drawn into a `side`×`side` RGBA buffer.
    static func rgbaSample(of image: CGImage, side: Int) -> [UInt8]? {
        var bytes = [UInt8](repeating: 0, count: side * side * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8,
                bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else {
                return false
            }
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        return drawn ? bytes : nil
    }

    /// How many of the four sides must be one flat colour.
    private static let minimumFlatSides = 3

    /// A side's colour when nearly all its pixels are close to their mean, else `nil`.
    private static func flatColour(_ pixels: [[Double]]) -> [Double]? {
        let count = Double(pixels.count)
        let mean = (0..<3).map { channel in pixels.reduce(0.0) { $0 + $1[channel] } / count }
        let close = pixels.filter { isClose($0, mean) }
        guard Double(close.count) / count >= flatShare else {
            return nil
        }
        // Only the pixels of the flat colour: a strip along one end of the side (a GitHub card's
        // language bar) would tint the mean.
        return (0..<3).map { channel in close.reduce(0.0) { $0 + $1[channel] } / Double(close.count) }
    }

    private static func isClose(_ a: [Double], _ b: [Double]) -> Bool {
        (0..<3).allSatisfy { abs(a[$0] - b[$0]) <= tolerance }
    }

    /// The four sides of the sample (top, bottom, left, right), as RGB triples.
    private static func sides(_ bytes: [UInt8], side: Int) -> [[[Double]]] {
        let pixel = { (x: Int, y: Int) -> [Double] in
            let index = (y * side + x) * 4
            return [Double(bytes[index]), Double(bytes[index + 1]), Double(bytes[index + 2])]
        }
        let last = side - 1
        return [
            (0..<side).map { pixel($0, 0) },
            (0..<side).map { pixel($0, last) },
            (0..<side).map { pixel(0, $0) },
            (0..<side).map { pixel(last, $0) },
        ]
    }
}

/// Black bars baked into a picture: YouTube's `hqdefault.jpg` is a 4:3 frame around a 16:9
/// video, and filled into a card the bars would show as black rectangles.
enum Letterbox {
    /// The side of the sample the bars are measured on: enough to find a bar, cheap to scan.
    private static let sampleSide = 64
    /// A row or column this dark (0–255, every channel) counts as part of a bar.
    private static let darkLimit: UInt8 = 24
    /// Bars thinner than this share of the picture are left: a dark edge is not a letterbox.
    private static let minimumBarShare = 0.04

    /// The picture without its black bars, or the picture itself when it has none.
    static func trimmed(_ image: CGImage) -> CGImage {
        guard let pixels = sample(image) else {
            return image
        }
        let side = sampleSide
        let isDarkRow = { (y: Int) in (0..<side).allSatisfy { x in pixels.isDark(x: x, y: y) } }
        let isDarkColumn = { (x: Int) in (0..<side).allSatisfy { y in pixels.isDark(x: x, y: y) } }
        let top = (0..<side).prefix(while: isDarkRow).count
        let bottom = (0..<side).reversed().prefix(while: isDarkRow).count
        let left = (0..<side).prefix(while: isDarkColumn).count
        let right = (0..<side).reversed().prefix(while: isDarkColumn).count
        let minimum = Int((Double(side) * minimumBarShare).rounded(.up))
        let rows = (top >= minimum ? top : 0, bottom >= minimum ? bottom : 0)
        let columns = (left >= minimum ? left : 0, right >= minimum ? right : 0)
        guard rows.0 + rows.1 + columns.0 + columns.1 > 0, rows.0 + rows.1 < side,
            columns.0 + columns.1 < side
        else {
            return image
        }
        let scaleX = Double(image.width) / Double(side)
        let scaleY = Double(image.height) / Double(side)
        // One sample pixel in, so a soft edge of the bar does not stay as a dark line.
        let inset = 1
        let crop = CGRect(
            x: Double(columns.0 + (columns.0 > 0 ? inset : 0)) * scaleX,
            y: Double(rows.0 + (rows.0 > 0 ? inset : 0)) * scaleY,
            width: Double(side - columns.0 - columns.1 - (columns.0 > 0 ? inset : 0)
                - (columns.1 > 0 ? inset : 0)) * scaleX,
            height: Double(side - rows.0 - rows.1 - (rows.0 > 0 ? inset : 0)
                - (rows.1 > 0 ? inset : 0)) * scaleY
        ).integral
        return image.cropping(to: crop) ?? image
    }

    /// The picture drawn into a small RGBA buffer.
    private static func sample(_ image: CGImage) -> Sample? {
        let side = sampleSide
        var bytes = [UInt8](repeating: 0, count: side * side * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: side,
                height: side,
                bitsPerComponent: 8,
                bytesPerRow: side * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else {
                return false
            }
            context.interpolationQuality = .low
            // Flipped so row 0 is the picture's top, as in `cropping(to:)`.
            context.translateBy(x: 0, y: CGFloat(side))
            context.scaleBy(x: 1, y: -1)
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        return drawn ? Sample(bytes: bytes, side: side, darkLimit: darkLimit) : nil
    }

    private struct Sample {
        let bytes: [UInt8]
        let side: Int
        let darkLimit: UInt8

        func isDark(x: Int, y: Int) -> Bool {
            let index = (y * side + x) * 4
            let alpha = bytes[index + 3]
            guard alpha > 200 else {
                return false
            }
            return bytes[index] <= darkLimit && bytes[index + 1] <= darkLimit
                && bytes[index + 2] <= darkLimit
        }
    }
}
