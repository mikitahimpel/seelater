import Foundation
import SeeLaterPlatform
import Testing

struct SafariPagesTests {
    @Test func opensOnlyWebPages() throws {
        #expect(SafariPages.canOpen(try #require(URL(string: "https://example.com/a"))))
        #expect(SafariPages.canOpen(try #require(URL(string: "HTTP://example.com/"))))
        #expect(!SafariPages.canOpen(try #require(URL(string: "mailto:someone@example.com"))))
        #expect(!SafariPages.canOpen(try #require(URL(string: "about:blank"))))
    }
}
