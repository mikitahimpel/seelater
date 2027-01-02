import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

@testable import SeeLaterUI

@Suite struct CoverLayoutTests {
    private func layout(_ kind: CoverKind?, _ aspect: CGFloat = 1.5, _ frame: CoverFrame)
        -> CoverLayout
    {
        CoverLayout.layout(kind: kind, frame: frame)
    }

    @Test(arguments: [CoverFrame.thumbnail, .card, .hero])
    func aPhotoFillsEveryFrame(frame: CoverFrame) {
        #expect(layout(.photo, 1.5, frame).treatment == .fill)
    }

    @Test func aCardInAThumbnailIsTheSamePictureAsOnTheLinksPage() {
        #expect(layout(.card, 2, .thumbnail).treatment == .fit(inset: 0.06))
    }

    @Test func aCardInACardFrameIsWholeWithRoomRound() {
        #expect(layout(.card, 2, .card).treatment == .fit(inset: 0.06))
    }

    @Test func aCardInTheHeroIsWholeWithTheOneInset() {
        #expect(layout(.card, 2, .hero).treatment == .fit(inset: 0.06))
    }

    @Test func aLogoShrinksAsTheFrameGrows() {
        #expect(layout(.logo, 1, .thumbnail).treatment == .centred(share: 0.6))
        #expect(layout(.logo, 1, .card).treatment == .centred(share: 0.4))
        #expect(layout(.logo, 1, .hero).treatment == .centred(share: 0.3))
    }

    @Test(arguments: [CoverFrame.thumbnail, .card])
    func noPictureInASmallFrameIsTheSitesIcon(frame: CoverFrame) {
        #expect(layout(nil, 1.5, frame).treatment == .siteIcon(share: 0.55))
    }

    @Test func noPictureInTheHeroIsTheWell() {
        #expect(layout(nil, 1.5, .hero).treatment == .well)
    }

    @Test func onlyTheHeroHasItsOwnAspect() {
        #expect(CoverFrame.thumbnail.aspect(namesPicture: true) == nil)
        #expect(CoverFrame.card.aspect(namesPicture: true) == nil)
    }

    @Test func theHeroReservesThreeToTwoBeforeItsPictureLoads() {
        #expect(CoverFrame.hero.aspect(namesPicture: true) == 1.5)
    }

    @Test func aLinkWithNoPictureNamedGivesTheHeroTwoToOne() {
        #expect(CoverFrame.hero.aspect(namesPicture: false) == 2)
    }

    @Test(arguments: CoverFrame.allCases, CoverKind.allCases)
    func aVideoFrameIsWholeInEveryFrameWhateverItsKind(frame: CoverFrame, kind: CoverKind) {
        let layout = CoverLayout.layout(kind: kind, frame: frame, videoFrame: true)
        #expect(layout.treatment == .videoFrame)
    }

    @Test(arguments: CoverFrame.allCases)
    func aVideoThatNamesAPictureIsSixteenToNineInEveryFrame(frame: CoverFrame) {
        #expect(frame.aspect(namesPicture: true, isVideo: true) == CGFloat(16) / 9)
    }

    @Test func aVideoWithNoPictureKeepsTheShapeOfAnyLink() {
        #expect(CoverFrame.thumbnail.aspect(namesPicture: false, isVideo: true) == nil)
        #expect(CoverFrame.card.aspect(namesPicture: false, isVideo: true) == nil)
        #expect(CoverFrame.hero.aspect(namesPicture: false, isVideo: true) == 2)
    }

    @Test(arguments: [CoverFrame.thumbnail, .card])
    func aVideoWithNoPictureInASmallFrameIsTheSitesIcon(frame: CoverFrame) {
        let layout = CoverLayout.layout(kind: nil, frame: frame, videoFrame: true)
        #expect(layout.treatment == .siteIcon(share: 0.55))
    }

    @Test func aVideoWithNoPictureInTheHeroIsTheWell() {
        #expect(CoverLayout.layout(kind: nil, frame: .hero, videoFrame: true).treatment == .well)
    }
}

@Suite struct CoverBarsTests {
    private static let cardGround = CGColor(srgbRed: 0.94, green: 0.937, blue: 0.925, alpha: 1)

    /// A shop's product picture: a light grey card (caption, two rods, footnote) between white
    /// bars above and below, saved as a JPEG.
    private func greyCardBetweenWhiteBars() throws -> Data {
        let width = 800
        let height = 1420
        let bar = 180
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.setFillColor(Self.cardGround)
        context.fill(CGRect(x: 0, y: bar, width: width, height: height - 2 * bar))
        context.setFillColor(CGColor(gray: 0.15, alpha: 1))
        context.fill(CGRect(x: 320, y: height - bar - 110, width: 160, height: 40))
        context.fill(CGRect(x: 360, y: 420, width: 5, height: 560))
        context.fill(CGRect(x: 440, y: 420, width: 5, height: 560))
        context.fill(CGRect(x: 180, y: bar + 60, width: 440, height: 18))
        let data = NSMutableData()
        let destination = try #require(
            CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil)
        )
        let options = [kCGImageDestinationLossyCompressionQuality: 0.7] as CFDictionary
        CGImageDestinationAddImage(destination, context.makeImage()!, options)
        #expect(CGImageDestinationFinalize(destination))
        return data as Data
    }

    @Test func whiteBarsAroundAGreyCardAreCutAndTheCardSitsOnItsOwnGrey() async throws {
        let picture = try #require(await CoverPicture.decode(try greyCardBetweenWhiteBars()))
        #expect(picture.kind == .card)
        let ground = try #require(picture.flatEdge?.components)
        #expect(ground.prefix(3).allSatisfy { abs($0 - 0.937) < 0.02 })
    }

    @Test func aCardIsWholeInEveryFrameSoNothingOfItIsCut() {
        for frame in CoverFrame.allCases {
            #expect(CoverLayout.layout(kind: .card, frame: frame).treatment == .fit(inset: 0.06))
        }
    }

    @Test func aTallPhotoStaysAPhotoAndFills() async throws {
        let context = CGContext(
            data: nil, width: 600, height: 1000, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        for row in 0..<100 {
            let shade = CGFloat(row) / 100
            context.setFillColor(CGColor(
                srgbRed: 0.2 + shade * 0.6, green: 0.4, blue: 0.8 - shade * 0.6, alpha: 1
            ))
            context.fill(CGRect(x: 0, y: row * 10, width: 600, height: 10))
        }
        for column in 0..<60 {
            context.setFillColor(CGColor(gray: CGFloat(column % 7) / 7, alpha: 0.3))
            context.fill(CGRect(x: column * 10, y: 0, width: 5, height: 1000))
        }
        let data = NSMutableData()
        let destination = try #require(
            CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        )
        CGImageDestinationAddImage(destination, context.makeImage()!, nil)
        #expect(CGImageDestinationFinalize(destination))
        let picture = try #require(await CoverPicture.decode(data as Data))
        #expect(picture.kind == .photo)
        #expect(picture.image.height == 1000)
        #expect(CoverLayout.layout(kind: .photo, frame: .hero).treatment == .fill)
    }
}

@Suite struct CoverKindTests {
    private func kind(
        flat: Bool, _ width: Int, _ height: Int, content: CGSize = CGSize(width: 0.9, height: 0.8)
    ) -> CoverKind {
        CoverKind.classify(
            hasFlatEdge: flat, pixelWidth: width, pixelHeight: height, contentExtent: content
        )
    }

    @Test func variedEdgesArePhotos() {
        #expect(kind(flat: false, 1200, 630) == .photo)
        #expect(kind(flat: false, 256, 256) == .photo)
    }

    @Test func aFlatEdgedPictureFilledWithTextIsACard() {
        #expect(kind(flat: true, 1200, 600) == .card)
    }

    @Test func aFlatEdgedSmallSquareIsALogo() {
        #expect(kind(flat: true, 256, 256) == .logo)
    }

    @Test func aFlatEdgedBigSquareFilledWithContentIsACard() {
        #expect(kind(flat: true, 600, 600) == .card)
    }

    @Test func aSmallMarkOnFlatGroundIsALogo() {
        #expect(kind(flat: true, 600, 600, content: CGSize(width: 0.35, height: 0.35)) == .logo)
        #expect(kind(flat: true, 1200, 630, content: CGSize(width: 0.3, height: 0.4)) == .logo)
    }

    @Test func aWideTextBlockIsNotAMark() {
        #expect(kind(flat: true, 1200, 630, content: CGSize(width: 0.6, height: 0.3)) == .card)
    }
}

@Suite struct CoverCropTests {
    private let frame = CGSize(width: 100, height: 100)

    @Test func aSubjectOnTheLeftOfAWidePictureStaysIn() {
        let origin = CoverCrop.origin(
            pictureAspect: 2, frame: frame, focus: CGPoint(x: 0.2, y: 0.5)
        )
        #expect(origin.x == 0)
        #expect(origin.y == 0)
    }

    @Test func aSubjectNearTheMiddleIsCentred() {
        let origin = CoverCrop.origin(
            pictureAspect: 2, frame: frame, focus: CGPoint(x: 0.5, y: 0.5)
        )
        #expect(origin.x == -50)
    }

    @Test func theCropNeverLeavesAGap() {
        let origin = CoverCrop.origin(
            pictureAspect: 2, frame: frame, focus: CGPoint(x: 0.95, y: 0.5)
        )
        #expect(origin.x == -100)
    }

    @Test func aSubjectAtTheTopOfATallPictureKeepsTheTop() {
        let origin = CoverCrop.origin(
            pictureAspect: 0.5, frame: frame, focus: CGPoint(x: 0.5, y: 0.15)
        )
        #expect(origin.y == 0)
    }

    @Test func aSubjectOffCentreMovesTheCropItsWay() {
        let origin = CoverCrop.origin(
            pictureAspect: 3, frame: frame, focus: CGPoint(x: 0.6, y: 0.5)
        )
        #expect(origin.x == -130)
    }
}

@Suite struct SubjectTests {
    @Test func attentionFindsABrightBlockOnTheLeft() async {
        let side = 256
        let context = CGContext(
            data: nil, width: side * 2, height: side, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(CGColor(red: 0.1, green: 0.1, blue: 0.15, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: side * 2, height: side))
        context.setFillColor(CGColor(red: 1, green: 0.9, blue: 0.3, alpha: 1))
        context.fill(CGRect(x: 30, y: 90, width: 90, height: 90))
        let focus = await Subject.focus(in: context.makeImage()!)
        #expect(focus != nil)
        #expect((focus?.x ?? 1) < 0.5)
    }
}
