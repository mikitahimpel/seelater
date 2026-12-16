import Foundation
import Testing
@testable import SeeLaterPlatform

struct LinkTextTests {
    @Test func findsTheFirstWebLinkInText() {
        let text = "Read this: https://example.com/a?b=1 and https://example.org/c"
        #expect(LinkText.firstWebURL(in: text)?.absoluteString == "https://example.com/a?b=1")
    }

    @Test func ignoresLinksThatAreNotWeb() {
        #expect(LinkText.firstWebURL(in: "write to mailto:someone@example.com") == nil)
    }

    @Test func aTypedBareAddressGetsHTTPS() {
        #expect(LinkText.webURL(typed: " example.com/notes ")?.absoluteString
            == "https://example.com/notes")
    }

    @Test func aTypedLinkIsKeptAsIs() {
        #expect(LinkText.webURL(typed: "http://example.com")?.absoluteString
            == "http://example.com")
    }

    @Test func wordsAndNumbersAreNoAddress() {
        #expect(LinkText.webURL(typed: "hello") == nil)
        #expect(LinkText.webURL(typed: "1.5") == nil)
        #expect(LinkText.webURL(typed: "two words") == nil)
        #expect(LinkText.webURL(typed: "   ") == nil)
    }
}
