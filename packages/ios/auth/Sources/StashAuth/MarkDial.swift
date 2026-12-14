import CoreGraphics
import Foundation

/// The sign-in screen's rings as a dial under a finger: they turn by the angle the finger sweeps
/// around the mark's centre, and stay where they are let go, so a new touch never makes them
/// jump. A tick passes every 7°, the turn between two steps of the mark.
struct MarkDial: Equatable {
    /// The turn between two ticks, in degrees: one step of the mark.
    static let tickDegrees = 7.0

    /// The rings' turn in degrees, clockwise positive (as on screen, where y grows downward).
    private(set) var turn: Double = 0
    /// The finger's angle around the centre at its last move; `nil` while no finger turns it.
    private var lastAngle: Double?

    /// The tick the turn has reached, for a haptic each time it changes.
    var tick: Int {
        Int((turn / Self.tickDegrees).rounded(.down))
    }

    /// Turns by the angle between the finger's last position and this one. The first move of a
    /// touch only takes hold.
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

    /// The turn from one angle to another the short way round, so crossing ±180° (left of the
    /// centre) doesn't read as a whole turn back.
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
