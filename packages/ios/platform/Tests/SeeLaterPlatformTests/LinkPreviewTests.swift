import Foundation
import Testing
@testable import SeeLaterPlatform

struct LinkPreviewTests {
    private let page = URL(string: "https://www.example.com/a/b")!

    @Test func readsTheOpenGraphTitleAndResolvesTheImage() {
        let html = """
        <html><head><title>Fallback</title>
        <meta property="og:title" content="Tom &amp; Jerry">
        <meta content='/cover.png' property='og:image'></head></html>
        """
        let preview = LinkPreviewParser.parse(html: html, url: page)
        #expect(preview.title == "Tom & Jerry")
        #expect(preview.imageURL == URL(string: "https://www.example.com/cover.png"))
        #expect(preview.host == "example.com")
    }

    @Test func fallsBackToTheTitleTag() {
        let preview = LinkPreviewParser.parse(html: "<title>\n Hello </title>", url: page)
        #expect(preview.title == "Hello")
        #expect(preview.imageURL == nil)
        #expect(!preview.isVideo)
    }

    @Test func aPageOfTypeVideoIsAVideo() {
        let html = #"<meta property="og:type" content="video.other">"#
        #expect(LinkPreviewParser.parse(html: html, url: page).isVideo)
    }

    @Test func aPageThatNamesItsVideoIsAVideo() {
        let html = #"<meta property="og:video:url" content="https://example.com/embed/a">"#
        #expect(LinkPreviewParser.parse(html: html, url: page).isVideo)
    }

    @Test func anArticleIsNotAVideo() {
        let html = #"<meta property="og:type" content="article">"#
        #expect(!LinkPreviewParser.parse(html: html, url: page).isVideo)
    }
}
