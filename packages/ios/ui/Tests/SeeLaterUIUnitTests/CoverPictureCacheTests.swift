import CoreGraphics
import Foundation
import Testing

@testable import SeeLaterUI

private actor Downloads {
    private(set) var urls: [URL] = []
    private let answers: [URL: CoverPicture.Fetched]

    init(_ answers: [URL: CoverPicture.Fetched]) {
        self.answers = answers
    }

    func answer(_ url: URL) -> CoverPicture.Fetched {
        urls.append(url)
        return answers[url] ?? .unreachable
    }
}

@Suite struct CoverPictureCacheTests {
    private let first = URL(string: "https://example.com/first.jpg")!
    private let second = URL(string: "https://example.com/second.jpg")!

    private func picture(focus: CGPoint = CGPoint(x: 0.3, y: 0.6)) -> CoverPicture {
        let context = CGContext(
            data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        return CoverPicture(image: context.makeImage()!, kind: .photo, focus: focus)
    }

    private func cache(_ answers: [URL: CoverPicture.Fetched]) -> (CoverPictureCache, Downloads) {
        let downloads = Downloads(answers)
        return (CoverPictureCache { await downloads.answer($0) }, downloads)
    }

    @Test func nothingIsKnownBeforeALoad() {
        let (cache, _) = cache([:])
        guard case .unknown = cache.resolution(for: [first]) else {
            Issue.record("expected unknown")
            return
        }
    }

    @Test func aLoadedPictureIsReadBackWithoutAnotherDownload() async {
        let loaded = picture()
        let (cache, downloads) = cache([first: .picture(loaded)])
        _ = await cache.picture(for: [first])
        guard case .picture(let known) = cache.resolution(for: [first]) else {
            Issue.record("expected the picture")
            return
        }
        #expect(known == loaded)
        #expect(known.focus == CGPoint(x: 0.3, y: 0.6))
        _ = await cache.picture(for: [first])
        #expect(await downloads.urls == [first])
    }

    @Test func aRejectedPictureIsFinalAndTheFallbackIsUsed() async {
        let loaded = picture()
        let (cache, downloads) = cache([first: .rejected, second: .picture(loaded)])
        let result = await cache.picture(for: [first, second])
        #expect(result == loaded)
        _ = await cache.picture(for: [first, second])
        #expect(await downloads.urls == [first, second])
        guard case .picture = cache.resolution(for: [first, second]) else {
            Issue.record("expected the fallback's picture")
            return
        }
    }

    @Test func everyUrlRejectedMeansTheWellIsFinal() async {
        let (cache, _) = cache([first: .rejected])
        #expect(await cache.picture(for: [first]) == nil)
        guard case .none = cache.resolution(for: [first]) else {
            Issue.record("expected none")
            return
        }
    }

    @Test func anUnreachablePictureIsAskedForAgain() async {
        let (cache, downloads) = cache([:])
        #expect(await cache.picture(for: [first]) == nil)
        #expect(await cache.picture(for: [first]) == nil)
        #expect(await downloads.urls == [first, first])
        guard case .unknown = cache.resolution(for: [first]) else {
            Issue.record("expected unknown")
            return
        }
    }

    @Test func largePicturesAreEvictedByTheirDecodedSize() async {
        let side = 1024
        let context = CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        let big = CoverPicture(image: context.makeImage()!, kind: .photo)
        let budget = big.decodedBytes * 4
        let urls = (0..<40).map { URL(string: "https://example.com/\($0).jpg")! }
        let answers = Dictionary(uniqueKeysWithValues: urls.map { ($0, CoverPicture.Fetched.picture(big)) })
        let downloads = Downloads(answers)
        let cache = CoverPictureCache(countLimit: 150, byteLimit: budget) {
            await downloads.answer($0)
        }
        for url in urls {
            _ = await cache.picture(for: [url])
        }
        let kept = urls.filter {
            if case .picture = cache.resolution(for: [$0]) { return true }
            return false
        }
        #expect(kept.count <= 5)
        #expect(kept.contains(urls.last!))
        #expect(!kept.contains(urls.first!))
    }

    private func icon(alpha: CGFloat) -> CGImage {
        let context = CGContext(
            data: nil, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(CGColor(red: 0.9, green: 0.1, blue: 0.1, alpha: alpha))
        context.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 24, y: 24, width: 16, height: 16))
        return context.makeImage()!
    }

    @Test func siteIconsAreKeptByPageMissesToo() async {
        let cache = SiteIconCache()
        let image = icon(alpha: 1)
        #expect(cache.icon(forPage: "https://example.com/a") == nil)
        let found = await cache.icon(forPage: "https://example.com/a") { _ in image }
        #expect(found?.image === image)
        #expect(cache.icon(forPage: "https://example.com/a")?.image === image)
        _ = await cache.icon(forPage: "https://none.example.com/") { _ in nil }
        guard case .none = cache.lookup(forPage: "https://none.example.com/") else {
            Issue.record("a site without an icon is remembered")
            return
        }
    }

    @Test func anOpaqueIconLendsItsEdgeToTheCover() {
        let backdrop = SiteIcon(image: icon(alpha: 1)).backdrop
        #expect((backdrop?.components?.first ?? 0) > 0.85)
    }

    @Test func aShapedIconSitsOnTheNeutralFill() {
        #expect(SiteIcon(image: icon(alpha: 0)).backdrop == nil)
    }

    private func mark(red: CGFloat, green: CGFloat, blue: CGFloat) -> CGImage {
        let context = CGContext(
            data: nil, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.clear(CGRect(x: 0, y: 0, width: 64, height: 64))
        context.setFillColor(CGColor(red: red, green: green, blue: blue, alpha: 1))
        context.fillEllipse(in: CGRect(x: 8, y: 8, width: 48, height: 48))
        return context.makeImage()!
    }

    @Test func aBlackMarkOnClearNeedsAPlate() {
        let icon = SiteIcon(image: mark(red: 0.05, green: 0.05, blue: 0.05))
        #expect(icon.isDarkMarkOnClear)
        #expect(!icon.isOpaqueToTheEdge)
    }

    @Test func aLightOrColouredMarkOnClearStandsOnItsOwn() {
        #expect(!SiteIcon(image: mark(red: 0.95, green: 0.95, blue: 0.95)).isDarkMarkOnClear)
        #expect(!SiteIcon(image: mark(red: 0.9, green: 0.4, blue: 0.1)).isDarkMarkOnClear)
    }

    @Test func anOpaqueDarkIconNeedsNoPlate() {
        let opaque = SiteIcon(image: icon(alpha: 1))
        #expect(opaque.isOpaqueToTheEdge)
        #expect(!opaque.isDarkMarkOnClear)
    }
}

@Suite struct EdgeColoursTests {
    @Test func aTallPictureOnWhiteBandsTakesItsSidesForTheRoomBeside() throws {
        let context = CGContext(
            data: nil, width: 80, height: 142, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 80, height: 142))
        context.setFillColor(CGColor(red: 0.2, green: 0.2, blue: 0.2, alpha: 1))
        context.fill(CGRect(x: 30, y: 20, width: 20, height: 100))
        let image = context.makeImage()!
        let picture = CoverPicture(
            image: image, kind: .photo, edges: EdgeColours.of(image)
        )
        let backdrop = try #require(picture.backdrop(in: CGSize(width: 76, height: 76)))
        #expect((backdrop.components?.first ?? 0) > 0.95)
    }
}
