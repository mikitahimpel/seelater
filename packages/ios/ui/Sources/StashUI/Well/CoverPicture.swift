import Foundation
import ImageIO
import SwiftUI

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

/// A decoded cover picture and its pixel aspect.
struct CoverPicture: Equatable, @unchecked Sendable {
    let image: CGImage
    /// The colour all round the picture's edge when it is one flat colour (a GitHub card's white,
    /// a logo's background), or `nil` for a photo, whose edge varies. A flat-edged picture is
    /// shown whole on this colour; a photo fills its frame (`PictureInFrame`).
    var flatEdge: CGColor?

    var aspect: CGFloat {
        CGFloat(image.width) / CGFloat(image.height)
    }

    /// Downloads and decodes `url`, or `nil` when it fails or `CoverPictureRules` rejects it.
    static func load(_ url: URL) async -> CoverPicture? {
        guard let (data, response) = try? await URLSession.shared.data(from: url) else {
            return nil
        }
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            return nil
        }
        return decode(data)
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
        return CoverPicture(image: image, flatEdge: FlatEdge.colour(of: image))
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
        guard drawn else {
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

    /// How many of the four sides must be one flat colour.
    private static let minimumFlatSides = 3

    /// A side's colour when nearly all its pixels are close to their mean, else `nil`.
    private static func flatColour(_ pixels: [[Double]]) -> [Double]? {
        let count = Double(pixels.count)
        let mean = (0..<3).map { channel in pixels.reduce(0.0) { $0 + $1[channel] } / count }
        let close = pixels.filter { isClose($0, mean) }
        return Double(close.count) / count >= flatShare ? mean : nil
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
