import Foundation
import Sentry
import Testing

@testable import SeeLaterCrashReporting

@Suite struct CrashScrubberTests {
    @Test func redactsUrlsEmailsAndTokens() {
        let text = "failed https://example.com/a?q=secret for me@example.com Bearer abc123"
        let token = String(repeating: "a1", count: 20)
        let result = CrashScrubber.redact(text + " " + token)
        #expect(!result.contains("example.com"))
        #expect(!result.contains("secret"))
        #expect(!result.contains("abc123"))
        #expect(!result.contains(token))
        #expect(result.contains("[url]"))
        #expect(result.contains("[email]"))
    }

    @Test func redactsCustomSchemesAndTruncates() {
        #expect(CrashScrubber.redact("open seelater://link/42") == "open [url]")
        let long = String(repeating: "word ", count: 100)
        #expect(CrashScrubber.redact(long).count <= CrashScrubber.maximumTextLength + 1)
    }

    @Test func eventLosesUserRequestAndExtras() throws {
        let event = Event()
        event.user = User(userId: "someone")
        event.request = SentryRequest()
        event.request?.url = "https://example.com/private"
        event.extra = ["title": "My secret page"]
        event.serverName = "Someone's iPhone"
        event.transaction = "https://example.com/x"
        event.message = SentryMessage(formatted: "bad link https://example.com/p")
        let exception = Exception(value: "title: a@example.com", type: "Error")
        event.exceptions = [exception]

        let scrubbed = try #require(CrashScrubber.scrub(event))

        #expect(scrubbed.user == nil)
        #expect(scrubbed.request == nil)
        #expect(scrubbed.extra == nil)
        #expect(scrubbed.serverName == nil)
        #expect(scrubbed.transaction == nil)
        #expect(scrubbed.message?.formatted == "bad link [url]")
        #expect(scrubbed.exceptions?.first?.value == "title: [email]")
    }

    @Test func httpBreadcrumbKeepsOnlyMethodAndStatus() throws {
        let crumb = Breadcrumb(level: .info, category: "http")
        crumb.message = "GET https://example.com/secret"
        crumb.setData(value: "https://example.com/secret", key: "url")
        crumb.setData(value: "q=private", key: "http.query")
        crumb.setData(value: "GET", key: "method")
        crumb.setData(value: 200, key: "status_code")

        let scrubbed = try #require(CrashScrubber.scrub(crumb))

        #expect(scrubbed.message == nil)
        #expect(Set(scrubbed.data?.keys.map { $0 } ?? []) == ["method", "status_code"])
    }

    @Test func unknownBreadcrumbCategoriesAreDropped() {
        for category in ["ui.tap", "navigation", "touch", "ui.lifecycle", "console", "custom"] {
            let crumb = Breadcrumb(level: .info, category: category)
            crumb.message = "Search for tax forms"
            #expect(CrashScrubber.scrub(crumb) == nil)
        }
    }

    @Test func lifecycleBreadcrumbKeepsStateOnly() throws {
        let crumb = Breadcrumb(level: .info, category: "app.lifecycle")
        crumb.message = "title of a tab"
        crumb.setData(value: "background", key: "state")
        crumb.setData(value: "A tab title", key: "title")

        let scrubbed = try #require(CrashScrubber.scrub(crumb))

        #expect(scrubbed.message == nil)
        #expect(scrubbed.data?["state"] as? String == "background")
        #expect(scrubbed.data?["title"] == nil)
    }

    @Test func eventBreadcrumbsAreScrubbedToo() throws {
        let kept = Breadcrumb(level: .info, category: "app.lifecycle")
        let dropped = Breadcrumb(level: .info, category: "ui.tap")
        let event = Event()
        event.breadcrumbs = [kept, dropped]

        let scrubbed = try #require(CrashScrubber.scrub(event))

        #expect(scrubbed.breadcrumbs?.count == 1)
    }
}
