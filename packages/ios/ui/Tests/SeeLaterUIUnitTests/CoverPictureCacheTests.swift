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

    @Test func siteIconsAreKeptByPage() {
        let cache = SiteIconCache()
        let context = CGContext(
            data: nil, width: 2, height: 2, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        let icon = context.makeImage()!
        #expect(cache.icon(forPage: "https://example.com/a") == nil)
        cache.store(icon, forPage: "https://example.com/a")
        #expect(cache.icon(forPage: "https://example.com/a") === icon)
    }
}
