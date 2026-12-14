import SwiftUI

/// The light of the mark's core opening over the whole screen, for the moment a screen hands
/// over to the next one: from `startedAt`, after `delay`, the warm light spreads from the core
/// until it fills the screen, brightest at the core. It is only ever shown in passing, never at
/// rest.
public struct CoreBloom: View {
    /// At full progress the light reaches this far past the farthest corner, so its soft edge is
    /// off screen.
    private static let reachBeyondCorner: CGFloat = 1.15
    /// How opaque the light is at the core, and a little under halfway out, at full progress.
    /// It thins toward the edges, so it reads as the core's light, not a coloured screen.
    private static let coreOpacity = 0.95
    private static let midOpacity = 0.4

    /// The core's centre in global coordinates.
    let center: CGPoint?
    /// When the hand-over started; `nil` while there is none.
    let startedAt: Date?
    let delay: TimeInterval
    let duration: TimeInterval

    @State private var origin: CGPoint = .zero

    public init(center: CGPoint?, startedAt: Date?, delay: TimeInterval, duration: TimeInterval) {
        self.center = center
        self.startedAt = startedAt
        self.delay = delay
        self.duration = duration
    }

    public var body: some View {
        let schedule = AnimationTimelineSchedule(
            minimumInterval: 1.0 / 120,
            paused: startedAt == nil
        )
        return TimelineView(schedule) { timeline in
            Canvas { context, size in
                draw(in: &context, size: size, progress: progress(at: timeline.date))
            }
        }
        .onGeometryChange(for: CGPoint.self) { proxy in
            proxy.frame(in: .global).origin
        } action: { newOrigin in
            origin = newOrigin
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// 0 until the delay has passed, then rising to 1 with an ease-out.
    private func progress(at date: Date) -> Double {
        guard let startedAt else {
            return 0
        }
        let linear = (date.timeIntervalSince(startedAt) - delay) / duration
        let clamped = min(max(linear, 0), 1)
        return 1 - pow(1 - clamped, 3)
    }

    private func draw(in context: inout GraphicsContext, size: CGSize, progress: Double) {
        guard let center, progress > 0 else {
            return
        }
        let local = CGPoint(x: center.x - origin.x, y: center.y - origin.y)
        let farthestX = max(local.x, size.width - local.x)
        let farthestY = max(local.y, size.height - local.y)
        let farthest = hypot(farthestX, farthestY)
        let radius = max(farthest * Self.reachBeyondCorner * CGFloat(progress), 1)
        let strength = min(progress * 1.4, 1)
        let gradient = Gradient(stops: [
            .init(color: BrandPalette.coreLight.opacity(Self.coreOpacity * strength), location: 0),
            .init(color: BrandPalette.copper.opacity(Self.midOpacity * strength), location: 0.4),
            .init(color: BrandPalette.copper.opacity(0), location: 1),
        ])
        context.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .radialGradient(gradient, center: local, startRadius: 0, endRadius: radius)
        )
    }
}
