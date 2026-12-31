import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import SeeLaterPlatform

func iconPNG(side: Int) -> Data {
    let context = CGContext(
        data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    context.setFillColor(red: 1, green: 0.5, blue: 0, alpha: 1)
    context.fill(CGRect(x: 0, y: 0, width: side, height: side))
    let output = NSMutableData()
    let destination = CGImageDestinationCreateWithData(output, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, context.makeImage()!, nil)
    CGImageDestinationFinalize(destination)
    return output as Data
}

/// An .ico with a 16 px frame first and a 64 px one second, as many sites ship them.
func twoSizeICO() -> Data {
    let output = NSMutableData()
    let type = "com.microsoft.ico" as CFString
    let destination = CGImageDestinationCreateWithData(output, type, 2, nil)!
    for side in [16, 64] {
        let source = CGImageSourceCreateWithData(iconPNG(side: side) as CFData, nil)!
        let frame = CGImageSourceCreateImageAtIndex(source, 0, nil)!
        CGImageDestinationAddImage(destination, frame, nil)
    }
    CGImageDestinationFinalize(destination)
    return output as Data
}

actor Asked {
    var urls: [String] = []
    func add(_ url: URL) { urls.append(url.absoluteString) }
}

enum Answer {
    case icon(side: Int)
    case page(String)
    case body(Data)
    case status(Int)
}

struct SiteIconLoaderTests {
    private static let sharp = SiteIconLoader.sharpPixelSize

    private func loader(
        asked: Asked,
        answers: [String: Answer],
        directory: URL? = nil
    ) -> SiteIconLoader {
        SiteIconLoader(
            cacheDirectory: directory,
            fetch: { url in
                await asked.add(url)
                switch answers[url.absoluteString] {
                case .icon(let side):
                    return .init(data: iconPNG(side: side), statusCode: 200)
                case .page(let html):
                    return .init(data: Data(html.utf8), statusCode: 200)
                case .body(let data):
                    return .init(data: data, statusCode: 200)
                case .status(let status):
                    return .init(data: Data("nope".utf8), statusCode: status)
                case nil:
                    return .init(data: Data(), statusCode: 404)
                }
            }
        )
    }

    @Test func theSitesOwnAppleTouchIconComesFirst() async {
        let asked = Asked()
        let icons = loader(asked: asked, answers: [
            "https://shop.example.com/apple-touch-icon.png": .icon(side: 180),
            "https://shop.example.com/favicon.ico": .icon(side: 32),
        ])
        let image = await icons.icon(forPage: "https://shop.example.com/a")
        #expect(image?.width == 180)
        #expect(await asked.urls == ["https://shop.example.com/apple-touch-icon.png"])
    }

    @Test func theIconThePageDeclaresComesBeforeTheFavicon() async {
        let asked = Asked()
        let html = #"<link rel="apple-touch-icon" sizes="180x180" href="/icons/touch.png">"#
        let icons = loader(asked: asked, answers: [
            "https://video.example.com/": .page(html),
            "https://video.example.com/icons/touch.png": .icon(side: 180),
            "https://video.example.com/favicon.ico": .icon(side: 16),
        ])
        let image = await icons.icon(forPage: "https://video.example.com/watch?v=1")
        #expect(image?.width == 180)
        #expect(await asked.urls == [
            "https://video.example.com/apple-touch-icon.png",
            "https://video.example.com/",
            "https://video.example.com/icons/touch.png",
        ])
    }

    @Test func theFaviconIsTriedWhenThePageDeclaresNothing() async {
        let asked = Asked()
        let icons = loader(asked: asked, answers: [
            "https://shop.example.com/favicon.ico": .icon(side: Self.sharp),
        ])
        let image = await icons.icon(forPage: "https://shop.example.com/a")
        #expect(image != nil)
        #expect(await asked.urls == [
            "https://shop.example.com/apple-touch-icon.png",
            "https://shop.example.com/",
            "https://shop.example.com/favicon.ico",
        ])
    }

    @Test func aSmallIconIsKeptOnlyUntilALargerOneTurnsUp() async {
        let asked = Asked()
        let html = #"<link rel="icon" href="/small.png" sizes="32x32">"#
        let icons = loader(asked: asked, answers: [
            "https://s.example.com/": .page(html),
            "https://s.example.com/small.png": .icon(side: 32),
            "https://s.example.com/favicon.ico": .icon(side: 48),
        ])
        let image = await icons.icon(forPage: "https://s.example.com/")
        #expect(image?.width == 48)
    }

    @Test func theLargestFrameOfAnICOIsUsed() async {
        let icons = loader(asked: Asked(), answers: [
            "https://ico.example.com/favicon.ico": .body(twoSizeICO()),
        ])
        let image = await icons.icon(forPage: "https://ico.example.com/")
        #expect(image?.width == 64)
    }

    @Test func aSiteWithNoIconAnswersNilAndIsNotAskedAgain() async {
        let asked = Asked()
        let icons = loader(asked: asked, answers: [:])
        #expect(await icons.icon(forPage: "https://none.example.com/a") == nil)
        #expect(await icons.icon(forPage: "https://none.example.com/b") == nil)
        #expect(await asked.urls.count == 3)
    }

    @Test func aBodyThatIsNotAPictureCountsAsNoIcon() async {
        let icons = loader(asked: Asked(), answers: [
            "https://html.example.com/apple-touch-icon.png": .status(201),
        ])
        #expect(await icons.icon(forPage: "https://html.example.com/") == nil)
    }

    @Test func oneRequestServesEveryTabOfTheSite() async {
        let asked = Asked()
        let icons = loader(
            asked: asked,
            answers: ["https://a.example.com/apple-touch-icon.png": .icon(side: 180)]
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
            asked: first,
            answers: ["https://d.example.com/favicon.ico": .icon(side: Self.sharp)],
            directory: directory
        )
        _ = await one.icon(forPage: "https://d.example.com/")

        let second = Asked()
        let two = loader(asked: second, answers: [:], directory: directory)
        #expect(await two.icon(forPage: "https://d.example.com/x") != nil)
        #expect(await second.urls.isEmpty)
    }

    @Test func theBrowsersReportedIconIsTheLastTry() async {
        let asked = Asked()
        let icons = loader(
            asked: asked, answers: ["https://cdn.example.net/i.png": .icon(side: Self.sharp)]
        )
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
