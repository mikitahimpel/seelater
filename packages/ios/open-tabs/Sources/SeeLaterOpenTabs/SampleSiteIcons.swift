import CoreGraphics
import Foundation
import ImageIO
import SeeLaterPlatform

/// Made-up site icons for the demo's made-up hosts: a flat colour and a simple mark, chosen from
/// the host so each site keeps its own icon.
public enum SampleSiteIcons {
    static let side = 128

    public static let loader = SiteIconLoader(cacheDirectory: nil) { url in
        guard let host = url.host(), url.path() == "/apple-touch-icon.png" else {
            return nil
        }
        return png(for: host).map { SiteIconLoader.FetchedFile(data: $0, statusCode: 200) }
    }

    enum Mark: CaseIterable {
        case disc
        case ring
        case square
        case bars
        case triangle
        case halfDisc
    }

    // Muted, flat colours: warm and earthy, no purples.
    static let fills: [(red: CGFloat, green: CGFloat, blue: CGFloat)] = [
        (0.80, 0.33, 0.22),
        (0.18, 0.42, 0.36),
        (0.15, 0.30, 0.48),
        (0.86, 0.66, 0.24),
        (0.22, 0.22, 0.22),
        (0.55, 0.40, 0.28),
        (0.40, 0.55, 0.30),
        (0.70, 0.25, 0.32),
        (0.30, 0.52, 0.62),
    ]

    static func png(for host: String) -> Data? {
        let number = stableNumber(host)
        let fill = fills[number % fills.count]
        let mark = Mark.allCases[(number / fills.count) % Mark.allCases.count]
        guard let image = draw(mark, fill: fill) else {
            return nil
        }
        return encode(image)
    }

    // FNV-1a: `hashValue` changes between launches, and an icon must not.
    static func stableNumber(_ text: String) -> Int {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        return Int(hash % UInt64(Int32.max))
    }

    private static func draw(
        _ mark: Mark,
        fill: (red: CGFloat, green: CGFloat, blue: CGFloat)
    ) -> CGImage? {
        guard let context = CGContext(
            data: nil,
            width: side,
            height: side,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        let bounds = CGRect(x: 0, y: 0, width: side, height: side)
        let background = CGColor(srgbRed: fill.red, green: fill.green, blue: fill.blue, alpha: 1)
        context.setFillColor(background)
        context.fill(bounds)
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.setStrokeColor(CGColor(gray: 1, alpha: 1))
        drawMark(mark, in: context, bounds: bounds.insetBy(dx: 36, dy: 36))
        return context.makeImage()
    }

    private static func drawMark(_ mark: Mark, in context: CGContext, bounds: CGRect) {
        switch mark {
        case .disc:
            context.fillEllipse(in: bounds)
        case .ring:
            context.setLineWidth(12)
            context.strokeEllipse(in: bounds.insetBy(dx: 6, dy: 6))
        case .square:
            let rounded = CGPath(
                roundedRect: bounds, cornerWidth: 10, cornerHeight: 10, transform: nil
            )
            context.addPath(rounded)
            context.fillPath()
        case .bars:
            let bar = bounds.height / 5
            for index in [0, 2, 4] {
                let y = bounds.minY + CGFloat(index) * bar
                context.fill(CGRect(x: bounds.minX, y: y, width: bounds.width, height: bar))
            }
        case .triangle:
            context.move(to: CGPoint(x: bounds.minX, y: bounds.minY))
            context.addLine(to: CGPoint(x: bounds.maxX, y: bounds.minY))
            context.addLine(to: CGPoint(x: bounds.midX, y: bounds.maxY))
            context.closePath()
            context.fillPath()
        case .halfDisc:
            let center = CGPoint(x: bounds.midX, y: bounds.minY + bounds.height / 4)
            context.move(to: center)
            context.addArc(
                center: center,
                radius: bounds.width / 2,
                startAngle: 0,
                endAngle: .pi,
                clockwise: false
            )
            context.closePath()
            context.fillPath()
        }
    }

    private static func encode(_ image: CGImage) -> Data? {
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            output, "public.png" as CFString, 1, nil
        ) else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else {
            return nil
        }
        return output as Data
    }
}
