import CoreGraphics
import Testing

@testable import StashUI

@Suite struct PictureInFrameTests {
    @Test func aPictureCloseInShapeFillsItsFrame() {
        let youTube = CGFloat(16) / 9
        #expect(PictureInFrame.fills(pictureAspect: youTube, frame: CGSize(width: 370, height: 200)))
    }

    @Test func aWideCardInASquareIsFittedWhole() {
        #expect(!PictureInFrame.fills(pictureAspect: 2, frame: CGSize(width: 56, height: 56)))
    }

    @Test func aGitHubCardFillsTheDetailCover() {
        #expect(PictureInFrame.fills(pictureAspect: 2, frame: CGSize(width: 370, height: 200)))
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
