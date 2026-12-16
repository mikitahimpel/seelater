import CoreGraphics
import Foundation

struct MarkDial: Equatable {
    static let tickDegrees = 7.0

    private(set) var turn: Double = 0
    private var lastAngle: Double?

    var tick: Int {
        Int((turn / Self.tickDegrees).rounded(.down))
    }

    mutating func drag(to point: CGPoint, around center: CGPoint) {
        let angle = Self.degrees(from: center, to: point)
        defer { lastAngle = angle }
        guard let lastAngle else {
            return
        }
        turn += Self.shortestTurn(from: lastAngle, to: angle)
    }

    mutating func release() {
        lastAngle = nil
    }

    private static func degrees(from center: CGPoint, to point: CGPoint) -> Double {
        atan2(point.y - center.y, point.x - center.x) * 180 / .pi
    }

    private static func shortestTurn(from start: Double, to end: Double) -> Double {
        var delta = end - start
        if delta > 180 {
            delta -= 360
        } else if delta < -180 {
            delta += 360
        }
        return delta
    }
}
