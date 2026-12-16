import CoreGraphics
import Testing

@testable import SeeLaterAuth

struct MarkDialTests {
    let center = CGPoint(x: 100, y: 100)

    @Test func theFirstMoveOnlyTakesHold() {
        var dial = MarkDial()
        dial.drag(to: CGPoint(x: 200, y: 100), around: center)
        #expect(dial.turn == 0)
    }

    @Test func turnsByTheAngleTheFingerSweeps() {
        var dial = MarkDial()
        dial.drag(to: CGPoint(x: 200, y: 100), around: center)
        dial.drag(to: CGPoint(x: 100, y: 200), around: center)
        #expect(abs(dial.turn - 90) < 0.001)
        #expect(dial.tick == 12)
    }

    @Test func crossingTheLeftSideIsNoWholeTurnBack() {
        var dial = MarkDial()
        dial.drag(to: CGPoint(x: 0, y: 99), around: center)
        dial.drag(to: CGPoint(x: 0, y: 101), around: center)
        #expect(abs(dial.turn) < 2)
    }

    @Test func staysWhereItIsLetGoAndTakesHoldAgainWithoutAJump() {
        var dial = MarkDial()
        dial.drag(to: CGPoint(x: 200, y: 100), around: center)
        dial.drag(to: CGPoint(x: 100, y: 200), around: center)
        dial.release()
        dial.drag(to: CGPoint(x: 100, y: 0), around: center)
        #expect(abs(dial.turn - 90) < 0.001)
    }

    @Test func turningBackGivesNegativeTicks() {
        var dial = MarkDial()
        dial.drag(to: CGPoint(x: 200, y: 100), around: center)
        dial.drag(to: CGPoint(x: 200, y: 90), around: center)
        #expect(dial.turn < 0)
        #expect(dial.tick == -1)
    }
}
