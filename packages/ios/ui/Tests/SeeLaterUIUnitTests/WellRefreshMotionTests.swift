import Testing

@testable import SeeLaterUI

@Suite struct WellRefreshMotionTests {
    @Test func aWaveLeavesTheCoreAsTheRefreshStarts() {
        #expect(WellRefreshMotion.wave(at: 0) == 0)
    }

    @Test func aWaveReachesTheEdgeAndRestsBeforeTheNext() {
        let travel = WellRefreshMotion.waveTravel
        let period = WellRefreshMotion.wavePeriod
        #expect((WellRefreshMotion.wave(at: travel / 2) ?? 0) > 0.4)
        #expect(WellRefreshMotion.wave(at: (travel + period) / 2) == nil)
        #expect(WellRefreshMotion.wave(at: period) == 0)
    }

    @Test func theCoreIsBrightestAsAWaveLeaves() {
        let leaving = WellRefreshMotion.pose(elapsed: 0, wound: 0, reduceMotion: false)
        let resting = WellRefreshMotion.pose(
            elapsed: WellRefreshMotion.waveTravel + 0.1, wound: 0, reduceMotion: false
        )
        #expect(leaving.glow == 1)
        #expect(resting.glow == WellRefreshMotion.restingGlow)
    }

    @Test func reduceMotionKeepsTheWellStillAndLit() {
        let pose = WellRefreshMotion.pose(elapsed: 0.5, wound: 14, reduceMotion: true)
        #expect(pose == WellPose(turn: 14, glow: 1))
    }
}
