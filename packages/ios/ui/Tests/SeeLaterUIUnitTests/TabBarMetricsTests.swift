import Testing

@testable import SeeLaterUI

struct TabBarMetricsTests {
    @Test func portraitWithHomeIndicatorSitsTwentyOnePointsAboveTheEdge() {
        let metrics = TabBarMetrics(isCompactHeight: false, bottomSafeInset: 34)

        #expect(metrics.height == 62)
        #expect(metrics.bottomPadding == -13)
        #expect(metrics.sideMargin == 21)
    }

    @Test func withoutHomeIndicatorTheGapIsEightPoints() {
        let metrics = TabBarMetrics(isCompactHeight: false, bottomSafeInset: 0)

        #expect(metrics.bottomPadding == 8)
    }

    @Test func landscapeIsShorterAndCloserToTheSides() {
        let metrics = TabBarMetrics(isCompactHeight: true, bottomSafeInset: 21)

        #expect(metrics.height == 50)
        #expect(metrics.sideMargin == 8)
        #expect(metrics.bottomPadding == -13)
    }
}
