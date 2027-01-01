import CoreGraphics
import Testing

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
}

@Suite struct CoverWholeTests {
    private let square = CGSize(width: 76, height: 76)
    private let hero = CGSize(width: 390, height: 260)

    @Test func aTallProductShotIsShownWholeInASquare() {
        #expect(CoverCrop.showsWhole(pictureAspect: 800.0 / 1420, frame: square))
    }

    @Test func aTallProductShotIsShownWholeInTheHero() {
        #expect(CoverCrop.showsWhole(pictureAspect: 800.0 / 1420, frame: hero))
    }

    @Test func aWideSharingPictureFillsTheHero() {
        #expect(!CoverCrop.showsWhole(pictureAspect: 1.91, frame: hero))
    }

    @Test func aPictureNearTheFramesShapeFills() {
        #expect(!CoverCrop.showsWhole(pictureAspect: 4.0 / 3, frame: square))
        #expect(!CoverCrop.showsWhole(pictureAspect: 0.75, frame: square))
    }

    @Test func aWideSharingPictureIsShownWholeInASquare() {
        #expect(CoverCrop.showsWhole(pictureAspect: 1.91, frame: square))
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
    @Test func attentionFindsABrightBlockOnTheLeft() {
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
        let focus = Subject.focus(in: context.makeImage()!)
        #expect(focus != nil)
        #expect((focus?.x ?? 1) < 0.5)
    }
}
