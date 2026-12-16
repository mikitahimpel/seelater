@testable import SeeLaterUI
import Testing

struct SeededRandomTests {
    @Test func theSameSeedGivesTheSameCoverOnEveryLaunch() {
        var first = SeededRandom(seed: "https://example.com/slow-software")
        var second = SeededRandom(seed: "https://example.com/slow-software")
        let firstValues = (0..<8).map { _ in first.next() }
        let secondValues = (0..<8).map { _ in second.next() }
        #expect(firstValues == secondValues)
    }

    @Test func differentLinksGetDifferentCovers() {
        var first = SeededRandom(seed: "https://example.com/a")
        var second = SeededRandom(seed: "https://example.com/b")
        #expect(first.next() != second.next())
    }

    @Test func valuesStayInTheirRange() {
        var random = SeededRandom(seed: "https://example.org/range")
        for _ in 0..<1_000 {
            let value = random.value(in: 2...6)
            #expect(value >= 2 && value <= 6)
            #expect(random.index(5) < 5)
        }
    }
}
