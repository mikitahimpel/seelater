import CoreGraphics
import Testing

@testable import SeeLaterUI

struct CoverPictureRulesTests {
    @Test(arguments: [(1200, 630), (800, 800), (630, 1000), (200, 200), (1500, 500)])
    func normalPicturesBecomeCovers(size: (Int, Int)) {
        #expect(CoverPictureRules.accepts(pixelWidth: size.0, pixelHeight: size.1))
    }

    @Test(arguments: [(32, 32), (180, 180), (199, 400), (1500, 499), (400, 1300), (0, 0)])
    func faviconsAndStripsUseTheWell(size: (Int, Int)) {
        #expect(!CoverPictureRules.accepts(pixelWidth: size.0, pixelHeight: size.1))
    }

    private func picture(_ kind: CoverKind, width: Int) -> CoverPicture {
        let context = CGContext(
            data: nil, width: width, height: width / 2, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        return CoverPicture(image: context.makeImage()!, kind: kind)
    }

    @Test func aPictureWideEnoughToFillTheLeadCardLeadsIt() {
        #expect(CoverPictureRules.leads(picture(.photo, width: 760)))
        #expect(CoverPictureRules.leads(picture(.card, width: 1200)))
    }

    @Test func aSmallPictureOrNoneLeavesTheLeadCardWithoutOne() {
        #expect(!CoverPictureRules.leads(picture(.photo, width: 480)))
        #expect(!CoverPictureRules.leads(picture(.card, width: 600)))
        #expect(!CoverPictureRules.leads(nil))
    }

    @Test func aLogoLeadsAtAnySizeOnItsOwnGround() {
        #expect(CoverPictureRules.leads(picture(.logo, width: 300)))
    }
}
