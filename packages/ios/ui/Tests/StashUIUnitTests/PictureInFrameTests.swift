import CoreGraphics
import Testing

@testable import StashUI

@Suite struct FlatEdgeTests {
    private func picture(width: Int, height: Int, draw: (CGContext) -> Void) -> CGImage {
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        draw(context)
        return context.makeImage()!
    }

    /// A white 2:1 card with a dark block of "text" in the middle, as GitHub's og:image is.
    @Test func aCardOnWhiteHasAFlatWhiteEdge() {
        let card = picture(width: 600, height: 300) { context in
            context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: 600, height: 300))
            context.setFillColor(CGColor(red: 0.1, green: 0.1, blue: 0.1, alpha: 1))
            context.fill(CGRect(x: 60, y: 120, width: 300, height: 60))
        }
        let edge = FlatEdge.colour(of: card)
        #expect(edge != nil)
        #expect((edge?.components?.first ?? 0) > 0.95)
    }

    /// Stripes reaching every side, as a photo's varied edge does.
    @Test func aPhotoHasNoFlatEdge() {
        let photo = picture(width: 400, height: 300) { context in
            for stripe in 0..<20 {
                let shade = stripe.isMultiple(of: 2) ? 0.2 : 0.8
                context.setFillColor(CGColor(red: shade, green: 0.5, blue: 1 - shade, alpha: 1))
                context.fill(CGRect(x: stripe * 20, y: 0, width: 20, height: 300))
            }
        }
        #expect(FlatEdge.colour(of: photo) == nil)
    }
}

@Suite struct LetterboxTests {
    /// A 480×360 picture: black bars of 45 px above and below a grey 16:9 middle, as YouTube's
    /// `hqdefault.jpg` is.
    private func letterboxed() -> CGImage {
        let width = 480
        let height = 360
        let bar = 45
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.setFillColor(CGColor(red: 0.5, green: 0.6, blue: 0.5, alpha: 1))
        context.fill(CGRect(x: 0, y: bar, width: width, height: height - 2 * bar))
        return context.makeImage()!
    }

    @Test func blackBarsAreCutAway() {
        let trimmed = Letterbox.trimmed(letterboxed())
        let aspect = Double(trimmed.width) / Double(trimmed.height)
        #expect(trimmed.width == 480)
        #expect(abs(aspect - 16.0 / 9.0) < 0.12)
    }

    @Test func aPictureWithoutBarsStaysWhole() {
        let context = CGContext(
            data: nil, width: 300, height: 200, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 300, height: 200))
        let image = context.makeImage()!
        #expect(Letterbox.trimmed(image).width == 300)
        #expect(Letterbox.trimmed(image).height == 200)
    }
}
