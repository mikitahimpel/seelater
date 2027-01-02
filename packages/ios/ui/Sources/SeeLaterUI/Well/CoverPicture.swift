import Foundation
import CoreVideo
import ImageIO
import SwiftUI
import Vision

public enum CoverPictureRules {
    public static let minimumPixelWidth = 200
    public static let maximumAspect = 3.0

    public static func accepts(pixelWidth: Int, pixelHeight: Int) -> Bool {
        guard pixelWidth >= minimumPixelWidth, pixelHeight > 0 else {
            return false
        }
        let longest = Double(max(pixelWidth, pixelHeight))
        let shortest = Double(min(pixelWidth, pixelHeight))
        return longest / shortest <= maximumAspect
    }

    /// A lead card on a 402 pt iPhone is 362 pt wide: 1086 px at 3x, which the 1.5 upscale
    /// `CoverSharpness` allows from 724 px. A narrower photo or card would sit small in the card.
    public static let leadMinimumPixelWidth = 720

    static func leads(_ picture: CoverPicture?) -> Bool {
        guard let picture else {
            return false
        }
        switch picture.kind {
        case .logo:
            return true
        case .photo, .card:
            return picture.image.width >= leadMinimumPixelWidth
        }
    }
}

struct CoverPicture: Equatable, @unchecked Sendable {
    let image: CGImage
    let kind: CoverKind
    var flatEdge: CGColor?
    var focus = CGPoint(x: 0.5, y: 0.5)
    /// The picture as a video link shows it: as sent, with only even bars cut
    /// (`Letterbox.evenBarsCut`), never the card or logo trim. `Letterbox` alone would take a dark
    /// studio along the top of a frame for a bar.
    var videoFrame: CGImage

    init(
        image: CGImage, kind: CoverKind, flatEdge: CGColor? = nil,
        focus: CGPoint = CGPoint(x: 0.5, y: 0.5), videoFrame: CGImage? = nil
    ) {
        self.image = image
        self.kind = kind
        self.flatEdge = flatEdge
        self.focus = focus
        self.videoFrame = videoFrame ?? image
    }

    var aspect: CGFloat {
        CGFloat(image.width) / CGFloat(image.height)
    }

    var videoFrameAspect: CGFloat {
        CGFloat(videoFrame.width) / CGFloat(videoFrame.height)
    }

    /// Video thumbnails come 16:9 (`maxresdefault`, `mqdefault`), 4:3 with bars round a 16:9
    /// frame (`hqdefault`, `sddefault`) or, for an old 4:3 video, 4:3. A portrait or square
    /// picture of a video is not a frame to show whole in a 16:9 slot.
    static let videoFrameAspects: ClosedRange<CGFloat> = 1.3...1.85

    var isVideoFrame: Bool {
        Self.videoFrameAspects.contains(videoFrameAspect)
    }

    var decodedBytes: Int {
        let trimmed = image.bytesPerRow * image.height
        let frame = videoFrame.bytesPerRow * videoFrame.height
        return videoFrame === image ? trimmed : trimmed + frame
    }

    enum Fetched {
        case picture(CoverPicture)
        case rejected
        case unreachable
    }

    static func fetch(_ url: URL) async -> Fetched {
        guard let (data, response) = try? await URLSession.shared.data(from: url) else {
            return .unreachable
        }
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            return .rejected
        }
        let decoded = await Task.detached(priority: .utility) { await decode(data) }.value
        return decoded.map(Fetched.picture) ?? .rejected
    }

    static let maxDecodedSide = 2400

    private static func decodedImage(_ source: CGImageSource) -> CGImage? {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let width = properties[kCGImagePropertyPixelWidth] as? Int,
            let height = properties[kCGImagePropertyPixelHeight] as? Int,
            max(width, height) > maxDecodedSide
        else {
            return CGImageSourceCreateImageAtIndex(source, 0, nil)
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxDecodedSide,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    static func decode(_ data: Data) async -> CoverPicture? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let decoded = decodedImage(source)
        else {
            return nil
        }
        let image = Letterbox.trimmed(decoded)
        guard CoverPictureRules.accepts(pixelWidth: image.width, pixelHeight: image.height) else {
            return nil
        }
        let frame = Letterbox.evenBarsCut(decoded, keeping: videoFrameAspects)
        let edge = FlatEdge.colour(of: image)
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
            let mark = ContentExtent.crop(image, to: content) ?? image
            return CoverPicture(image: mark, kind: kind, flatEdge: background, videoFrame: frame)
        }
        if kind == .card {
            let trimmed = ContentExtent.crop(image, to: content) ?? image
            return CoverPicture(image: trimmed, kind: kind, flatEdge: edge, videoFrame: frame)
        }
        let focus = await Subject.focus(in: image)
        return CoverPicture(
            image: image, kind: kind, flatEdge: edge, focus: focus ?? CGPoint(x: 0.5, y: 0.5),
            videoFrame: frame
        )
    }
}

enum TwoTone {
    struct Colours {
        let background: CGColor
        let ink: CGColor
    }

    private static let side = 64
    private static let bucketShift = 4
    private static let tolerance = 48.0
    private static let separation = 96.0
    private static let minimumCoverage = 0.9
    private static let minimumShare = 0.04
    // Flat colours sit within a few levels of their mean; a soft photo in two hues spreads across
    // the whole tolerance. Antialiased edges of a mark take well under a quarter of the sample.
    private static let tightTolerance = 16.0
    private static let minimumTightCoverage = 0.75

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
        var tight = 0
        for y in 0..<side {
            for x in 0..<side {
                let sampled = pixel(bytes, x, y)
                let which = near(sampled)
                shares[which] += 1
                if isTight(sampled, first.mean, second.mean) {
                    tight += 1
                }
                if x == 0 || y == 0 || x == side - 1 || y == side - 1 {
                    onEdge[which] += 1
                }
            }
        }
        guard Double(shares[1] + shares[2]) / total >= minimumCoverage,
            Double(shares[1]) / total >= minimumShare, Double(shares[2]) / total >= minimumShare,
            Double(tight) / total >= minimumTightCoverage
        else {
            return nil
        }
        let (background, ink) = onEdge[1] >= onEdge[2]
            ? (first.mean, second.mean) : (second.mean, first.mean)
        return Colours(background: colour(background), ink: colour(ink))
    }

    private static func isTight(_ pixel: [Double], _ first: [Double], _ second: [Double]) -> Bool {
        min(distance(pixel, first), distance(pixel, second)) <= tightTolerance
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

enum Subject {
    private static let analysisSide = 256

    private static let subjectThreshold: Float = 0.5

    /// Vision's requests run here, one at a time, never on the cooperative pool. A request blocks
    /// its thread and needs pool threads for its own work: with a few pictures decoding at once
    /// on a Mac with few cores (the CI runner's VM), blocked requests took every pool thread and
    /// none could finish. The caller suspends instead of blocking, so the pool stays free.
    private static let queue = DispatchQueue(label: "SeeLaterUI.Subject", qos: .utility)

    static func focus(in image: CGImage) async -> CGPoint? {
        let small = SendableImage(image: shrunk(image))
        return await withCheckedContinuation { continuation in
            queue.async {
                let focus = saliencyMap(of: small.image).flatMap(centreOfMass(of:))
                continuation.resume(returning: focus)
            }
        }
    }

    private struct SendableImage: @unchecked Sendable {
        let image: CGImage
    }

    private static func saliencyMap(of image: CGImage) -> CVPixelBuffer? {
        let request = VNGenerateAttentionBasedSaliencyImageRequest()
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        guard (try? handler.perform([request])) != nil else {
            return nil
        }
        return request.results?.first?.pixelBuffer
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

enum ContentExtent {
    private static let side = 64
    private static let tolerance = 24.0

    private static let markMargin = 0.03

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
        return CGRect(
            x: Double(minX) / Double(side), y: Double(minY) / Double(side),
            width: Double(maxX - minX + 1) / Double(side),
            height: Double(maxY - minY + 1) / Double(side)
        )
    }
}

enum FlatEdge {
    private static let sampleSide = 32
    private static let tolerance = 14.0
    private static let flatShare = 0.92

    static func colour(of image: CGImage) -> CGColor? {
        let side = sampleSide
        guard let bytes = rgbaSample(of: image, side: side) else {
            return nil
        }
        let flatSides = Self.agreeingFlatSides(sides(bytes, side: side).compactMap(flatColour))
        guard flatSides.count >= minimumFlatSides else {
            return nil
        }
        let mean = (0..<3).map { channel in
            flatSides.reduce(0.0) { $0 + $1[channel] } / Double(flatSides.count)
        }
        return CGColor(
            srgbRed: mean[0] / 255, green: mean[1] / 255, blue: mean[2] / 255, alpha: 1
        )
    }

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

    private static let minimumFlatSides = 3

    private static func agreeingFlatSides(_ flat: [[Double]]) -> [[Double]] {
        let groups = flat.map { colour in flat.filter { isClose($0, colour) } }
        return groups.max { $0.count < $1.count } ?? []
    }

    private static func flatColour(_ pixels: [[Double]]) -> [Double]? {
        let count = Double(pixels.count)
        let mean = (0..<3).map { channel in pixels.reduce(0.0) { $0 + $1[channel] } / count }
        let close = pixels.filter { isClose($0, mean) }
        guard Double(close.count) / count >= flatShare else {
            return nil
        }
        return (0..<3).map { channel in close.reduce(0.0) { $0 + $1[channel] } / Double(close.count) }
    }

    private static func isClose(_ a: [Double], _ b: [Double]) -> Bool {
        (0..<3).allSatisfy { abs(a[$0] - b[$0]) <= tolerance }
    }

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

/// Cuts flat bars a site put round its picture: black letterbox bars, or white bars above and
/// below a light card. A bar is a run of rows (or columns) in one flat colour, taken from the
/// outermost row; it ends where the picture's own ground starts, even a ground only a little off
/// the bar's colour (a light grey card between white bars).
enum Letterbox {
    private static let sampleSide = 64
    private static let darkLimit: UInt8 = 24
    /// JPEG noise moves a flat bar a few levels; a light grey card's ground sits 15 or more off
    /// white, so the bar ends there.
    private static let barTolerance = 8
    private static let minimumBarShare = 0.04

    /// Bars in sample lines (of `sampleSide`) on each side, on one axis only.
    struct Bars: Equatable {
        var top = 0
        var bottom = 0
        var left = 0
        var right = 0

        /// Even letterbox or pillarbox bars: a bar on both sides of one axis, about as long.
        var areEven: Bool {
            let rows = top > 0 && bottom > 0 && abs(top - bottom) <= Letterbox.evenTolerance
            let columns = left > 0 && right > 0 && abs(left - right) <= Letterbox.evenTolerance
            return rows || columns
        }
    }

    /// Sample lines two even bars may differ by: JPEG ringing at a bar's inner edge.
    static let evenTolerance = 2

    static func trimmed(_ image: CGImage) -> CGImage {
        guard let bars = bars(of: image) else {
            return image
        }
        return crop(image, bars: bars, inset: 1)
    }

    /// Cuts only even bars, at their edge (a 4:3 thumbnail's bars round a 16:9 frame, a 4:3 video
    /// pillarboxed in 16:9), and only when what is left is still one of `shapes`. A dark studio
    /// along one edge of a frame is part of the frame.
    static func evenBarsCut(_ image: CGImage, keeping shapes: ClosedRange<CGFloat>) -> CGImage {
        guard let bars = bars(of: image), bars.areEven else {
            return image
        }
        let cut = crop(image, bars: bars, inset: 0)
        let aspect = CGFloat(cut.width) / CGFloat(max(cut.height, 1))
        return shapes.contains(aspect) ? cut : image
    }

    static func bars(of image: CGImage) -> Bars? {
        guard let pixels = sample(image) else {
            return nil
        }
        let side = sampleSide
        let top = barLength(pixels, along: (0..<side).map { y in { x in (x, y) } })
        let bottom = barLength(pixels, along: (0..<side).reversed().map { y in { x in (x, y) } })
        let left = barLength(pixels, along: (0..<side).map { x in { y in (x, y) } })
        let right = barLength(pixels, along: (0..<side).reversed().map { x in { y in (x, y) } })
        let minimum = Int((Double(side) * minimumBarShare).rounded(.up))
        let bars = Bars(
            top: top >= minimum ? top : 0, bottom: bottom >= minimum ? bottom : 0,
            left: left >= minimum ? left : 0, right: right >= minimum ? right : 0
        )
        let rows = bars.top + bars.bottom
        let columns = bars.left + bars.right
        let barsOnOneAxis = (rows == 0) != (columns == 0)
        guard barsOnOneAxis, rows < side, columns < side else {
            return nil
        }
        return bars
    }

    /// `inset` cuts that many more sample lines past each bar, for a bar's soft inner edge.
    private static func crop(_ image: CGImage, bars: Bars, inset: Int) -> CGImage {
        let side = sampleSide
        let left = bars.left > 0 ? bars.left + inset : 0
        let right = bars.right > 0 ? bars.right + inset : 0
        let top = bars.top > 0 ? bars.top + inset : 0
        let bottom = bars.bottom > 0 ? bars.bottom + inset : 0
        let scaleX = Double(image.width) / Double(side)
        let scaleY = Double(image.height) / Double(side)
        let rect = CGRect(
            x: Double(left) * scaleX,
            y: Double(top) * scaleY,
            width: Double(side - left - right) * scaleX,
            height: Double(side - top - bottom) * scaleY
        ).integral
        return image.cropping(to: rect) ?? image
    }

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
            context.translateBy(x: 0, y: CGFloat(side))
            context.scaleBy(x: 1, y: -1)
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        return drawn ? Sample(bytes: bytes, side: side) : nil
    }

    private typealias Line = (Int) -> (x: Int, y: Int)

    /// How many lines from the outside in are one flat colour, the outermost line's.
    private static func barLength(_ pixels: Sample, along lines: [Line]) -> Int {
        guard let outermost = lines.first, let bar = pixels.flatColour(of: outermost) else {
            return 0
        }
        return lines.prefix { line in pixels.isLine(line, inColour: bar) }.count
    }

    private struct Sample {
        let bytes: [UInt8]
        let side: Int

        private static let opaqueAlpha: UInt8 = 200

        func flatColour(of line: Line) -> [Int]? {
            let first = pixel(line(0))
            guard let first, isLine(line, inColour: first) else {
                return nil
            }
            return first
        }

        func isLine(_ line: Line, inColour bar: [Int]) -> Bool {
            (0..<side).allSatisfy { index in
                guard let colour = pixel(line(index)) else {
                    return false
                }
                return Letterbox.matches(colour, bar)
            }
        }

        private func pixel(_ point: (x: Int, y: Int)) -> [Int]? {
            let index = (point.y * side + point.x) * 4
            guard bytes[index + 3] > Self.opaqueAlpha else {
                return nil
            }
            return [Int(bytes[index]), Int(bytes[index + 1]), Int(bytes[index + 2])]
        }
    }

    private static func matches(_ colour: [Int], _ bar: [Int]) -> Bool {
        let bothDark = isDark(colour) && isDark(bar)
        let close = (0..<3).allSatisfy { abs(colour[$0] - bar[$0]) <= barTolerance }
        return bothDark || close
    }

    private static func isDark(_ colour: [Int]) -> Bool {
        colour.allSatisfy { $0 <= Int(darkLimit) }
    }
}
