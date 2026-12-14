import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

@testable import StashPlatform

struct ImageThumbnailsTests {
    /// A plain PNG of `width` × `height` pixels.
    static func png(width: Int, height: Int) throws -> Data {
        let context = try #require(
            CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        )
        context.setFillColor(red: 0.9, green: 0.5, blue: 0.2, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try #require(context.makeImage())
        let output = NSMutableData()
        let destination = try #require(
            CGImageDestinationCreateWithData(output, UTType.png.identifier as CFString, 1, nil)
        )
        CGImageDestinationAddImage(destination, image, nil)
        #expect(CGImageDestinationFinalize(destination))
        return output as Data
    }

    @Test func shrinksTheLongerSideToTheLimit() throws {
        let data = try Self.png(width: 1200, height: 600)
        let jpeg = try #require(ImageThumbnails.downsample(data, maxPixelSize: 300))
        let source = try #require(CGImageSourceCreateWithData(jpeg as CFData, nil))
        let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
        #expect(image.width == 300)
        #expect(image.height == 150)
    }

    @Test func somethingThatIsNotAPictureGivesNothing() {
        #expect(ImageThumbnails.downsample(Data("not a picture".utf8), maxPixelSize: 300) == nil)
    }
}
