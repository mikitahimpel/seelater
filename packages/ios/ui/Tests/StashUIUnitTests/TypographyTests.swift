@testable import StashUI
import Testing

struct TypographyTests {
    @Test func aShortLastWordStaysWithTheWordBeforeIt() {
        #expect(StashTypography.title("Garden cities, a hundred years on")
            == "Garden cities, a hundred years\u{00A0}on")
        #expect(StashTypography.title("Plain") == "Plain")
    }

    @Test func aLongLastWordIsLeftFreeToWrap() {
        let title = "Notes on extraordinarily"
        #expect(StashTypography.title(title) == title)
    }

    @Test func metaPartsJoinWithAThinSpacedDot() {
        #expect(StashTypography.meta(["example.com", "", "2 hours ago"])
            == "example.com\u{2009}·\u{2009}2 hours ago")
    }

    @Test func cutsEndOnAWholeWordWithoutTrailingPunctuation() {
        let candidates = WholeWordsText.candidates(for: "Feed at night, shape in the morning.")
        #expect(candidates.first == "Feed at night, shape in the morning.")
        #expect(candidates.contains("Feed at night…"))
        #expect(!candidates.contains("Feed at night,…"))
        #expect(candidates.last == "Feed…")
    }
}
