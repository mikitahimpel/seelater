import SeeLaterPlatform
import Testing
@testable import SeeLaterCapture

@MainActor
struct CopiedLinkCacheTests {
    @Test func knowsNothingBeforeTheFirstLook() {
        let cache = CopiedLinkCache(pasteboard: FakePasteboard(holdsLink: true))
        #expect(cache.knownAnswer == nil)
    }

    @Test func keepsItsAnswerWhileThePasteboardStaysTheSame() async {
        let cache = CopiedLinkCache(pasteboard: FakePasteboard(holdsLink: true))
        #expect(await cache.refresh())
        #expect(cache.knownAnswer == true)
    }

    @Test func forgetsItsAnswerWhenSomethingNewIsCopied() async {
        let pasteboard = FakePasteboard(holdsLink: true)
        let cache = CopiedLinkCache(pasteboard: pasteboard)
        await cache.refresh()
        pasteboard.copy(holdingLink: false)
        #expect(cache.knownAnswer == nil)
        #expect(await cache.refresh() == false)
        #expect(cache.knownAnswer == false)
    }
}
