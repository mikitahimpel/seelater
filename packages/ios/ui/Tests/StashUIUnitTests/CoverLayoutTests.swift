import CoreGraphics
import Testing

@testable import StashUI

/// Every cell of the rule table (`CoverLayout`).
@Suite struct CoverLayoutTests {
    private func layout(_ kind: CoverKind?, _ aspect: CGFloat = 1.5, _ frame: CoverFrame)
        -> CoverLayout
    {
        CoverLayout.layout(kind: kind, pictureAspect: aspect, frame: frame)
    }

    @Test(arguments: [CoverFrame.thumbnail, .card, .hero])
    func aPhotoFillsEveryFrame(frame: CoverFrame) {
        #expect(layout(.photo, 1.5, frame).treatment == .fill)
    }

    @Test func aCardInAThumbnailIsTheSitesIcon() {
        #expect(layout(.card, 2, .thumbnail).treatment == .siteIcon(share: 0.55))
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

    @Test(arguments: [CoverFrame.thumbnail, .card, .hero])
    func noPictureIsTheWell(frame: CoverFrame) {
        #expect(layout(nil, 1.5, frame).treatment == .well)
    }

    @Test func onlyTheHeroFollowsThePicture() {
        #expect(layout(.photo, 1.5, .thumbnail).frameAspect == nil)
        #expect(layout(.photo, 1.5, .card).frameAspect == nil)
        #expect(layout(.photo, 1.5, .hero).frameAspect == 1.5)
    }

    @Test func theHeroAspectIsClampedBetweenSquareAndTwoToOne() {
        #expect(layout(.photo, 0.4, .hero).frameAspect == 1)
        #expect(layout(.photo, 2.9, .hero).frameAspect == 2)
        #expect(layout(.card, 2, .hero).frameAspect == 2)
        #expect(layout(.card, 1.78, .hero).frameAspect == 1.78)
    }

    @Test func aLogoOrNoPictureGivesTheHeroTwoToOne() {
        #expect(layout(.logo, 1, .hero).frameAspect == 2)
        #expect(layout(nil, 1, .hero).frameAspect == 2)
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
        // 2:1 scaled to 200×100: the subject at 20% is at x=40, and must be brought to the middle
        // as far as the picture allows (not past its left edge).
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
        // 3:1 → 300×100; subject at 0.6 → x=180, brought to 50: origin -130.
        let origin = CoverCrop.origin(
            pictureAspect: 3, frame: frame, focus: CGPoint(x: 0.6, y: 0.5)
        )
        #expect(origin.x == -130)
    }
}

@Suite struct SubjectTests {
    /// A dark picture with one bright block on the left: attention goes to the block.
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
