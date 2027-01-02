import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

@testable import SeeLaterUI

@Suite struct CoverTrimTests {
    private func whiteCard(content: CGRect) -> CGImage {
        let context = CGContext(
            data: nil, width: 1200, height: 600, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 1200, height: 600))
        context.setFillColor(CGColor(gray: 0.1, alpha: 1))
        context.fill(content)
        return context.makeImage()!
    }

    private func png(_ image: CGImage) -> Data {
        let data = NSMutableData()
        let destination = CGImageDestinationCreateWithData(
            data, UTType.png.identifier as CFString, 1, nil
        )!
        CGImageDestinationAddImage(destination, image, nil)
        CGImageDestinationFinalize(destination)
        return data as Data
    }

    @Test func aWhiteCardWithContentInTheMiddleIsTrimmedToIt() async throws {
        let card = whiteCard(content: CGRect(x: 300, y: 150, width: 600, height: 300))
        let picture = try #require(await CoverPicture.decode(png(card)))
        #expect(picture.kind == .card)
        #expect(picture.image.width < 800)
        #expect(picture.image.width >= 600)
        #expect(picture.image.height < 400)
        #expect(picture.image.height >= 300)
    }

    @Test func aCardThatFillsItsPictureIsNotCut() async throws {
        let card = whiteCard(content: CGRect(x: 60, y: 60, width: 1080, height: 480))
        let picture = try #require(await CoverPicture.decode(png(card)))
        #expect(picture.kind == .card)
        #expect(picture.image.width >= 1080)
    }

    @Test func aWholePictureKeepsOneInsetOnEverySide() {
        let room = CoverFit.room(in: CGSize(width: 360, height: 180), inset: 0.06)
        #expect(abs(room.width - (360 - 21.6)) < 0.01)
        #expect(abs(room.height - (180 - 21.6)) < 0.01)
    }

    @Test func theInsetNeverFallsUnderTheMinimum() {
        let room = CoverFit.room(in: CGSize(width: 156, height: 116), inset: 0.06)
        #expect(room.width == 156 - 2 * CoverFit.minimumInset)
        #expect(room.height == 116 - 2 * CoverFit.minimumInset)
    }
}
