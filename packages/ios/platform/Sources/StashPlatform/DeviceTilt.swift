import Foundation

#if os(iOS)
import CoreMotion
import UIKit
#endif

/// How far the device leans from where it was held when tilt started, smoothed, as -1 to 1 on
/// each axis. Covers lean with it a little. Off on macOS and without motion sensors (the
/// Simulator), where it stays at zero.
@MainActor
public final class DeviceTilt {
    /// Degrees of lean that count as a full tilt.
    private static let fullTilt: Double = 18
    /// How much of each new reading goes into the smoothed one: low, so a hand's tremor never
    /// shows.
    private static let smoothing: Double = 0.12
    /// Readings per second: smooth enough to follow a hand, light on the battery.
    private static let rate: Double = 30

    #if os(iOS)
    private let manager = CMMotionManager()
    private var reference: (pitch: Double, roll: Double)?
    #endif
    private var smoothed = (x: 0.0, y: 0.0)

    public init() {}

    /// Starts the sensors and calls `update` with each smoothed lean, until `stop()`.
    public func start(_ update: @escaping @MainActor (Double, Double) -> Void) {
        #if os(iOS)
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else {
            return
        }
        manager.deviceMotionUpdateInterval = 1 / Self.rate
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let attitude = motion?.attitude else {
                return
            }
            MainActor.assumeIsolated {
                self.take(pitch: attitude.pitch, roll: attitude.roll, update: update)
            }
        }
        #endif
    }

    public func stop() {
        #if os(iOS)
        manager.stopDeviceMotionUpdates()
        reference = nil
        #endif
    }

    #if os(iOS)
    private func take(
        pitch: Double,
        roll: Double,
        update: @MainActor (Double, Double) -> Void
    ) {
        // Lean is measured from how the phone was held at the start, not from flat.
        let start = reference ?? (pitch, roll)
        reference = start
        let degrees = 180 / Double.pi
        let x = Self.clamped((roll - start.roll) * degrees / Self.fullTilt)
        let y = Self.clamped((pitch - start.pitch) * degrees / Self.fullTilt)
        smoothed.x += (x - smoothed.x) * Self.smoothing
        smoothed.y += (y - smoothed.y) * Self.smoothing
        update(smoothed.x, smoothed.y)
    }
    #endif

    private static func clamped(_ value: Double) -> Double {
        min(max(value, -1), 1)
    }
}

/// The system's pull-to-refresh spinner. The app draws its own well in its place
/// (`StashUI`'s `wellRefresh`), so it hides the system's once at launch.
public enum SystemRefreshIndicator {
    @MainActor
    public static func hide() {
        #if os(iOS)
        UIRefreshControl.appearance().tintColor = .clear
        #endif
    }
}
