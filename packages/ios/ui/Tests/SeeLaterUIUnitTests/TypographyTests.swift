@testable import SeeLaterUI
import Testing

struct TypographyTests {
    @Test func aShortLastWordStaysWithTheWordBeforeIt() {
        #expect(SeeLaterTypography.title("Garden cities, a hundred years on")
            == "Garden cities, a hundred years\u{00A0}on")
        #expect(SeeLaterTypography.title("Plain") == "Plain")
    }

    @Test func aLongLastWordIsLeftFreeToWrap() {
        let title = "Notes on extraordinarily"
        #expect(SeeLaterTypography.title(title) == title)
    }

    @Test func metaPartsJoinWithASpacedDot() {
        #expect(MetaLine.text(["example.com", "", "2 hours ago"])
            == "example.com\u{2002}·\u{2002}2 hours ago")
    }

    @Test func cutsEndOnAWholeWordWithoutTrailingPunctuation() {
        let candidates = WholeWordsText.candidates(for: "Feed at night, shape in the morning.")
        #expect(candidates.first == "Feed at night, shape in the morning.")
        #expect(candidates.contains("Feed at night…"))
        #expect(!candidates.contains("Feed at night,…"))
        #expect(candidates.last == "Feed…")
    }
}
