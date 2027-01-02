import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

@testable import SeeLaterUI

/// Video thumbnails are designed frames: a title and a face reach the edges, so a video's frame
/// is shown whole in a 16:9 slot. They come 16:9, or 4:3 with black bars above and below.
@Suite struct CoverVideoTests {
    /// A designed frame: a face on the left, a title block reaching the right edge and, with
    /// `studio`, a near-black studio across its top third.
    private func drawFrame(in context: CGContext, _ frame: CGRect, studio: Bool) {
        let rows = Int(frame.height)
        for row in 0..<rows {
            let shade = CGFloat(row) / CGFloat(rows)
            let isStudio = studio && row > rows * 2 / 3
            context.setFillColor(
                isStudio
                    ? CGColor(gray: 0.02, alpha: 1)
                    : CGColor(srgbRed: 0.3 + shade * 0.5, green: 0.35, blue: 0.5, alpha: 1)
            )
            let y = frame.minY + CGFloat(row)
            context.fill(CGRect(x: frame.minX, y: y, width: frame.width, height: 1))
        }
        context.setFillColor(CGColor(srgbRed: 0.95, green: 0.8, blue: 0.65, alpha: 1))
        context.fillEllipse(in: CGRect(
            x: frame.minX + frame.width * 0.06, y: frame.minY + frame.height * 0.15,
            width: frame.width * 0.25, height: frame.height * 0.55
        ))
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(
            x: frame.minX + frame.width * 0.42, y: frame.minY + frame.height * 0.22,
            width: frame.width * 0.58, height: frame.height * 0.22
        ))
    }

    /// A black picture of `size` with a frame drawn in `frame`, saved as a JPEG.
    private func jpeg(size: CGSize, frame: CGRect, studio: Bool = false) throws -> Data {
        let context = CGContext(
            data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
            bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(CGColor(gray: 0, alpha: 1))
        context.fill(CGRect(origin: .zero, size: size))
        drawFrame(in: context, frame, studio: studio)
        let data = NSMutableData()
        let destination = try #require(
            CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil)
        )
        let options = [kCGImageDestinationLossyCompressionQuality: 0.7] as CFDictionary
        CGImageDestinationAddImage(destination, context.makeImage()!, options)
        #expect(CGImageDestinationFinalize(destination))
        return data as Data
    }

    @Test func aDarkStudioAlongTheTopOfAFrameStaysInIt() async throws {
        let size = CGSize(width: 480, height: 270)
        let data = try jpeg(size: size, frame: CGRect(origin: .zero, size: size), studio: true)
        let picture = try #require(await CoverPicture.decode(data))
        #expect(picture.image.height < 270)
        #expect(picture.videoFrame.width == 480)
        #expect(picture.videoFrame.height == 270)
        #expect(picture.isVideoFrame)
    }

    @Test func theEvenBarsOfAFourToThreeThumbnailAreCut() async throws {
        let data = try jpeg(
            size: CGSize(width: 480, height: 360),
            frame: CGRect(x: 0, y: 45, width: 480, height: 270)
        )
        let picture = try #require(await CoverPicture.decode(data))
        #expect(picture.videoFrame.width == 480)
        #expect(abs(picture.videoFrame.height - 270) <= 6)
        #expect(picture.isVideoFrame)
    }

    @Test func theBarsBesideAFourToThreeVideoInASixteenToNineThumbnailAreCut() async throws {
        let data = try jpeg(
            size: CGSize(width: 640, height: 360),
            frame: CGRect(x: 80, y: 0, width: 480, height: 360)
        )
        let picture = try #require(await CoverPicture.decode(data))
        #expect(abs(picture.videoFrame.width - 480) <= 10)
        #expect(picture.videoFrame.height == 360)
        #expect(picture.isVideoFrame)
    }

    @Test func barsThatRunIntoADarkStudioAreLeftForTheCentredFill() async throws {
        let data = try jpeg(
            size: CGSize(width: 480, height: 360),
            frame: CGRect(x: 0, y: 45, width: 480, height: 270), studio: true
        )
        let picture = try #require(await CoverPicture.decode(data))
        #expect(picture.videoFrame.height == 360)
        #expect(picture.isVideoFrame)
    }

    @Test func theBarsOfAFourToThreeThumbnailFallOutsideItsSixteenToNineSlot() {
        let slot = CGSize(width: 160, height: 90)
        let centre = CGPoint(x: 0.5, y: 0.5)
        let origin = CoverCrop.origin(pictureAspect: 4 / 3, frame: slot, focus: centre)
        let size = CoverCrop.coveredSize(pictureAspect: 4 / 3, frame: slot)
        let barShare: CGFloat = 45 / 360
        #expect(origin.x == 0)
        #expect(abs(-origin.y - size.height * barShare) < 0.001)
    }

    @Test func aSixteenToNineFrameLosesNothingInItsSlot() {
        let slot = CGSize(width: 160, height: 90)
        let size = CoverCrop.coveredSize(pictureAspect: 16 / 9, frame: slot)
        #expect(abs(size.width - slot.width) < 0.001)
        #expect(abs(size.height - slot.height) < 0.001)
    }

    @Test func onlyBarsOnBothSidesOfOneAxisAboutAsLongAreEven() {
        #expect(Letterbox.Bars(top: 8, bottom: 8).areEven)
        #expect(Letterbox.Bars(left: 8, right: 9).areEven)
        #expect(!Letterbox.Bars(top: 14, bottom: 8).areEven)
        #expect(!Letterbox.Bars(top: 20).areEven)
    }

    @Test(arguments: [16.0 / 9, 4.0 / 3, 1280.0 / 720])
    func landscapeVideoShapesAreFrames(aspect: Double) {
        #expect(CoverPicture.videoFrameAspects.contains(aspect))
    }

    @Test(arguments: [9.0 / 16, 1, 2.2])
    func portraitSquareAndPanoramaPicturesAreNotFrames(aspect: Double) {
        #expect(!CoverPicture.videoFrameAspects.contains(aspect))
    }
}
