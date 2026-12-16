import SwiftUI

public struct CoreBloom: View {
    private static let reachBeyondCorner: CGFloat = 1.15
    private static let coreOpacity = 0.95
    private static let midOpacity = 0.4

    let center: CGPoint?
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
