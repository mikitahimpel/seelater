import Foundation
import Testing

@testable import SeeLaterUI

struct SkeletonTests {
    @Test func breathesOnePeriodBetweenFullAndDimmed() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let half = start.addingTimeInterval(SkeletonMetrics.period / 2)
        let end = start.addingTimeInterval(SkeletonMetrics.period)
        #expect(abs(SkeletonMetrics.opacity(at: start) - 1) < 0.001)
        #expect(abs(SkeletonMetrics.opacity(at: half) - SkeletonMetrics.dimmedOpacity) < 0.001)
        #expect(abs(SkeletonMetrics.opacity(at: end) - 1) < 0.001)
    }

    @Test func widthsVaryBetweenNeighbours() {
        for index in 0..<5 {
            #expect(SkeletonWidths.title(index) != SkeletonWidths.title(index + 1))
        }
    }
}
