import Foundation
import Testing
@testable import SeeLaterPlatform

struct DeclaredIconsTests {
    private let page = URL(string: "https://www.example.com/")!

    private func urls(_ html: String) -> [String] {
        DeclaredIcons.urls(in: Data(html.utf8), page: page).map(\.absoluteString)
    }

    @Test func touchIconsComeFirstAndLargerBeforeSmaller() {
        let html = """
            <head>
            <link rel="icon" href="https://static.example.com/favicon.ico" type="image/x-icon">
            <link rel="apple-touch-icon-precomposed" href="/touch-152.png" sizes="152x152">
            <link rel="apple-touch-icon-precomposed" href="/touch-180.png" sizes="180x180">
            <link rel="icon" href="/large-icon.png" sizes="192x192"/>
            </head>
            """
        #expect(urls(html) == [
            "https://www.example.com/touch-180.png",
            "https://www.example.com/touch-152.png",
            "https://www.example.com/large-icon.png",
            "https://static.example.com/favicon.ico",
        ])
    }

    @Test func relativeLinksResolveAgainstThePage() {
        let html = #"<link rel="apple-touch-icon" sizes="180x180" href="/Content/icons/t.png">"#
        #expect(urls(html) == ["https://www.example.com/Content/icons/t.png"])
    }

    @Test func attributesMayComeInAnyOrderAndAnyQuotes() {
        let html = "<LINK href='https://cdn.example.com/64.png' rel='icon shortcut' sizes=64x64 />"
        #expect(urls(html) == ["https://cdn.example.com/64.png"])
    }

    @Test func svgMaskAndOtherLinksAreLeftOut() {
        let html = """
            <link rel="icon" type="image/svg+xml" href="/favicon.svg"/>
            <link rel="icon" href="y18.svg">
            <link rel="mask-icon" href="/pinned.svg" color="#000000">
            <link rel="fluid-icon" href="/fluidicon.png">
            <link rel="apple-touch-startup-image" href="/splash.png">
            <link rel="stylesheet" href="/icons.css">
            <link rel="icon" href="/favicon.png" sizes="32x32"/>
            """
        #expect(urls(html) == ["https://www.example.com/favicon.png"])
    }

    @Test func theSameIconNamedTwiceIsAskedOnce() {
        let html = """
            <link rel="apple-touch-icon" href="/t.png" sizes="144x144">
            <link rel="apple-touch-icon" href="/t.png" sizes="144x144">
            """
        #expect(urls(html) == ["https://www.example.com/t.png"])
    }

    @Test func aPageWithoutIconsNamesNone() {
        #expect(urls("<html><head><title>Example</title></head></html>").isEmpty)
    }
}
