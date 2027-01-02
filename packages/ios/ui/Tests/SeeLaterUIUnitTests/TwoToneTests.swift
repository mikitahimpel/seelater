import CoreGraphics
import Foundation
import ImageIO
import Testing

@testable import SeeLaterUI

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

    private func softBlobs() -> CGImage {
        let orange = CGColor(red: 1, green: 0.42, blue: 0.12, alpha: 1)
        let peach = CGColor(red: 0.99, green: 0.8, blue: 0.68, alpha: 1)
        return picture(width: 760, height: 570) { context in
            context.setFillColor(peach)
            context.fill(CGRect(x: 0, y: 0, width: 760, height: 570))
            let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: [orange, peach] as CFArray,
                locations: [0, 1]
            )!
            let blobs = [(80, 420, 260), (380, 260, 240), (640, 150, 200)]
            for (x, y, radius) in blobs {
                let centre = CGPoint(x: x, y: y)
                context.drawRadialGradient(
                    gradient, startCenter: centre, startRadius: 0, endCenter: centre,
                    endRadius: CGFloat(radius), options: []
                )
            }
        }
    }

    @Test func aSoftPhotoInTwoHuesIsNotTwoTone() {
        #expect(TwoTone.colours(of: softBlobs()) == nil)
    }

    @Test func aSoftPhotoInTwoHuesIsAPhoto() async throws {
        let image = softBlobs()
        let data = NSMutableData()
        let destination = try #require(
            CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil)
        )
        CGImageDestinationAddImage(destination, image, nil)
        #expect(CGImageDestinationFinalize(destination))
        #expect(await CoverPicture.decode(data as Data)?.kind == .photo)
    }

    @Test func aSingleFlatColourIsNotTwoTone() {
        let flat = picture(width: 100, height: 100) { context in
            context.setFillColor(CGColor(gray: 1, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: 100, height: 100))
        }
        #expect(TwoTone.colours(of: flat) == nil)
    }
}
