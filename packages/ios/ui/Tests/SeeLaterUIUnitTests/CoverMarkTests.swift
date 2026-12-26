import CoreGraphics
import Testing

@testable import SeeLaterUI

@Suite struct CoverMarkTests {
    private let white = CGColor(red: 1, green: 1, blue: 1, alpha: 1)

    private func picture(width: Int, height: Int, draw: (CGContext) -> Void) -> CGImage {
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(white)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        draw(context)
        return context.makeImage()!
    }

    private func logo() -> CGImage {
        picture(width: 600, height: 600) { context in
            context.setFillColor(CGColor(red: 0.9, green: 0.4, blue: 0.1, alpha: 1))
            context.fill(CGRect(x: 250, y: 250, width: 100, height: 100))
        }
    }

    @Test func aStripAlongTheBottomDoesNotTintTheEdgeColour() {
        let card = picture(width: 600, height: 300) { context in
            context.setFillColor(CGColor(red: 0.9, green: 0.4, blue: 0.1, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: 400, height: 12))
            context.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.9, alpha: 1))
            context.fill(CGRect(x: 400, y: 0, width: 200, height: 12))
            context.setFillColor(CGColor(red: 0.1, green: 0.1, blue: 0.1, alpha: 1))
            context.fill(CGRect(x: 80, y: 120, width: 300, height: 60))
        }
        let edge = FlatEdge.colour(of: card)
        #expect((edge?.components?.first ?? 0) > 0.99)
    }

    @Test func theContentBoxIsWhereTheMarkIs() {
        let box = ContentExtent.box(of: logo(), against: white)
        #expect(abs(box.minX - 0.42) < 0.03)
        #expect(abs(box.minY - 0.42) < 0.03)
        #expect(abs(box.width - 0.17) < 0.03)
    }

    @Test func theContentBoxKeepsAMarkAtTheTopOfTheImageAtTheTop() {
        let drawing = picture(width: 600, height: 800) { context in
            context.setFillColor(CGColor(red: 0.1, green: 0.1, blue: 0.1, alpha: 1))
            context.fill(CGRect(x: 200, y: 720, width: 200, height: 50))
            context.fill(CGRect(x: 290, y: 100, width: 20, height: 500))
        }
        let box = ContentExtent.box(of: drawing, against: white)
        #expect(box.minY < 0.1)
        #expect(box.maxY > 0.8)
        let cut = ContentExtent.crop(drawing, to: box)
        #expect((cut?.height ?? 0) >= 700)
    }

    @Test func aLogoIsCutToItsMarkWithAMargin() {
        let image = logo()
        let box = ContentExtent.box(of: image, against: white)
        let mark = ContentExtent.crop(image, to: box)
        #expect(mark != nil)
        #expect((mark?.width ?? 600) < 200)
        #expect((mark?.width ?? 0) >= 100)
    }

    @Test func nothingToCutGivesNoCrop() {
        #expect(ContentExtent.crop(picture(width: 10, height: 10) { _ in }, to: .zero) == nil)
    }
}
