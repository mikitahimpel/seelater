import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import StashPlatform

/// A 2×2 PNG, the smallest picture ImageIO reads.
func tinyPNG() -> Data {
    let context = CGContext(
        data: nil, width: 2, height: 2, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    context.setFillColor(red: 1, green: 0.5, blue: 0, alpha: 1)
    context.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
    let output = NSMutableData()
    let destination = CGImageDestinationCreateWithData(output, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, context.makeImage()!, nil)
    CGImageDestinationFinalize(destination)
    return output as Data
}

actor Asked {
    var urls: [String] = []
    func add(_ url: URL) { urls.append(url.absoluteString) }
}

struct SiteIconLoaderTests {
    /// A loader whose network answers `answers[url]` with that status: 200 a picture, 201 a body
    /// that is not a picture, anything else (or no entry) as given or 404.
    private func loader(
        asked: Asked,
        answers: [String: Int],
        directory: URL? = nil
    ) -> SiteIconLoader {
        let png = tinyPNG()
        return SiteIconLoader(
            cacheDirectory: directory,
            fetch: { url in
                await asked.add(url)
                guard let status = answers[url.absoluteString] else {
                    return .init(data: Data(), statusCode: 404)
                }
                return .init(data: status == 200 ? png : Data("nope".utf8), statusCode: status)
            }
        )
    }

    @Test func theSitesOwnAppleTouchIconComesFirst() async {
        let asked = Asked()
        let icons = loader(asked: asked, answers: [
            "https://shop.example.com/apple-touch-icon.png": 200,
            "https://shop.example.com/favicon.ico": 200,
        ])
        let image = await icons.icon(forPage: "https://shop.example.com/a")
        #expect(image != nil)
        #expect(await asked.urls == ["https://shop.example.com/apple-touch-icon.png"])
    }

    @Test func theFaviconIsTriedWhenThereIsNoTouchIconAndOnlyTheSiteIsAsked() async {
        let asked = Asked()
        let icons = loader(asked: asked, answers: ["https://shop.example.com/favicon.ico": 200])
        let image = await icons.icon(forPage: "https://shop.example.com/a")
        #expect(image != nil)
        #expect(await asked.urls == [
            "https://shop.example.com/apple-touch-icon.png",
            "https://shop.example.com/favicon.ico",
        ])
    }

    @Test func aSiteWithNoIconAnswersNilAndIsNotAskedAgain() async {
        let asked = Asked()
        let icons = loader(asked: asked, answers: [:])
        #expect(await icons.icon(forPage: "https://none.example.com/a") == nil)
        #expect(await icons.icon(forPage: "https://none.example.com/b") == nil)
        #expect(await asked.urls.count == 2)
    }

    @Test func aBodyThatIsNotAPictureCountsAsNoIcon() async {
        let asked = Asked()
        let icons = loader(asked: asked, answers: [
            "https://html.example.com/apple-touch-icon.png": 201,
        ])
        #expect(await icons.icon(forPage: "https://html.example.com/") == nil)
    }

    @Test func oneRequestServesEveryTabOfTheSite() async {
        let asked = Asked()
        let icons = loader(
            asked: asked, answers: ["https://a.example.com/apple-touch-icon.png": 200]
        )
        _ = await icons.icon(forPage: "https://a.example.com/1")
        _ = await icons.icon(forPage: "https://a.example.com/2")
        #expect(await asked.urls.count == 1)
    }

    @Test func anIconOnDiskSurvivesANewLoader() async {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "icons-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let first = Asked()
        let one = loader(
            asked: first, answers: ["https://d.example.com/favicon.ico": 200], directory: directory
        )
        _ = await one.icon(forPage: "https://d.example.com/")

        let second = Asked()
        let two = loader(asked: second, answers: [:], directory: directory)
        #expect(await two.icon(forPage: "https://d.example.com/x") != nil)
        #expect(await second.urls.isEmpty)
    }

    @Test func theBrowsersReportedIconIsTheLastTry() async {
        let asked = Asked()
        let icons = loader(asked: asked, answers: ["https://cdn.example.net/i.png": 200])
        let image = await icons.icon(
            forPage: "https://r.example.com/", reportedIcon: "https://cdn.example.net/i.png"
        )
        #expect(image != nil)
        #expect(await asked.urls.last == "https://cdn.example.net/i.png")
    }

    @Test func aPageThatIsNotWebHasNoIcon() async {
        let icons = loader(asked: Asked(), answers: [:])
        #expect(await icons.icon(forPage: "about:blank") == nil)
    }
}
