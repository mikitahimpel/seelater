import CoreGraphics
import ImageIO
import Testing
import UniformTypeIdentifiers

@testable import SeeLaterUI

@Suite struct CoverSharpnessTests {
    private func image(width: Int, height: Int) -> CGImage {
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(CGColor(red: 0.2, green: 0.5, blue: 0.7, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()!
    }

    @Test func aPhotoFillsWhenItNeedsAtMostTwiceThePixels() {
        let covered = CGSize(width: 393, height: 262)
        #expect(!CoverSharpness.needsLetterbox(
            covered: covered, imagePixels: CGSize(width: 1200, height: 800), scale: 3
        ))
        #expect(CoverSharpness.needsLetterbox(
            covered: covered, imagePixels: CGSize(width: 500, height: 333), scale: 3
        ))
    }

    @Test func aPhotoJustShortOfTheLeadCardFillsItRatherThanSittingInARing() {
        let leadCardOnALargePhone = CGSize(width: 390, height: 260)
        #expect(!CoverSharpness.needsLetterbox(
            covered: leadCardOnALargePhone, imagePixels: CGSize(width: 760, height: 507), scale: 3
        ))
    }

    @Test func reachIsInPointsAtTheDeviceScale() {
        let reach = CoverSharpness.reach(of: image(width: 600, height: 300), scale: 3)
        #expect(reach == CGSize(width: 300, height: 150))
    }

    @Test func aHugePictureIsDecodedNoLargerThanTheCap() throws {
        let big = image(width: CoverPicture.maxDecodedSide + 600, height: 1800)
        let data = NSMutableData()
        let destination = try #require(
            CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil)
        )
        CGImageDestinationAddImage(destination, big, nil)
        #expect(CGImageDestinationFinalize(destination))
        let picture = try #require(CoverPicture.decode(data as Data))
        #expect(max(picture.image.width, picture.image.height) <= CoverPicture.maxDecodedSide)
    }
}
