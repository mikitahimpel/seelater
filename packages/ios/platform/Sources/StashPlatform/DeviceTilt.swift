import Foundation

#if os(iOS)
import CoreMotion
import UIKit
#endif

@MainActor
public final class DeviceTilt {
    private static let fullTilt: Double = 18
    private static let smoothing: Double = 0.12
    private static let rate: Double = 30

    #if os(iOS)
    private let manager = CMMotionManager()
    private var reference: (pitch: Double, roll: Double)?
    #endif
    private var smoothed = (x: 0.0, y: 0.0)

    public init() {}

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

public enum SystemRefreshIndicator {
    @MainActor
    public static func hide() {
        #if os(iOS)
        UIRefreshControl.appearance().tintColor = .clear
        #endif
    }
}
