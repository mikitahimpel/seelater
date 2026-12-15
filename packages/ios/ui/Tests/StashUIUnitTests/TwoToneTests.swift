import CoreGraphics
import Testing

@testable import StashUI

@Suite struct TwoToneTests {
    private func picture(width: Int, height: Int, draw: (CGContext) -> Void) -> CGImage {
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        draw(context)
        return context.makeImage()!
    }

    /// A big black X-like wordmark reaching every side of a white picture: no flat edge.
    private func wordmark(ink: CGFloat, paper: CGFloat) -> CGImage {
        picture(width: 600, height: 600) { context in
            context.setFillColor(CGColor(gray: paper, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: 600, height: 600))
            context.setFillColor(CGColor(gray: ink, alpha: 1))
            context.move(to: CGPoint(x: 0, y: 0))
            context.addLine(to: CGPoint(x: 200, y: 0))
            context.addLine(to: CGPoint(x: 600, y: 600))
            context.addLine(to: CGPoint(x: 400, y: 600))
            context.fillPath()
            context.move(to: CGPoint(x: 0, y: 600))
            context.addLine(to: CGPoint(x: 200, y: 600))
            context.addLine(to: CGPoint(x: 600, y: 0))
            context.addLine(to: CGPoint(x: 400, y: 0))
            context.fillPath()
        }
    }

    @Test func aBlackWordmarkOnWhiteIsTwoTone() {
        let colours = TwoTone.colours(of: wordmark(ink: 0, paper: 1))
        #expect(colours != nil)
        #expect((colours?.background.components?.first ?? 0) > 0.9)
    }

    @Test func aWhiteWordmarkOnBlackHasABlackBackground() {
        let colours = TwoTone.colours(of: wordmark(ink: 1, paper: 0))
        #expect((colours?.background.components?.first ?? 1) < 0.1)
    }

    @Test func aPictureWithGradientsIsNotTwoTone() {
        let photo = picture(width: 400, height: 300) { context in
            let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: [
                    CGColor(red: 0.1, green: 0.2, blue: 0.6, alpha: 1),
                    CGColor(red: 0.9, green: 0.6, blue: 0.2, alpha: 1),
                ] as CFArray,
                locations: [0, 1]
            )!
            context.drawLinearGradient(
                gradient, start: .zero, end: CGPoint(x: 400, y: 300), options: []
            )
        }
        #expect(TwoTone.colours(of: photo) == nil)
    }

    @Test func aSingleFlatColourIsNotTwoTone() {
        let flat = picture(width: 100, height: 100) { context in
            context.setFillColor(CGColor(gray: 1, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: 100, height: 100))
        }
        #expect(TwoTone.colours(of: flat) == nil)
    }
}
