import SwiftUI

/// The mark's turned steps carried out over the whole screen: faint copper rings around a point
/// (the mark's centre), each turned 7° further than the one inside it, as the steps of the mark
/// are, on a dark slate field with a soft warm light at the centre. The rings ripple out on
/// appearance and then drift a few degrees back and forth over a minute; with Reduce Motion, or
/// when `drifts` is off, they only fade in and stand still.
public struct TurnedStepsBackground: View {
    /// The turn between two neighbouring steps, as in the mark.
    private static let turnPerStep: Angle = .degrees(7)
    /// The squircle exponent of the mark's steps (`n` in `|x|ⁿ + |y|ⁿ = 1`).
    private static let squircleExponent = 4.6
    /// Each ring is this much larger than the one inside it, so they spread out like the steps
    /// of a well seen from above.
    private static let ringGrowth = 1.3
    /// The first ring sits this far out from the mark's edge (as a share of its half-size).
    private static let firstRingScale = 1.32
    /// How far the drift turns the outermost ring, and how long one swing back and forth takes.
    /// One cycle a minute is far slower than the loops that make people queasy (about 5 s).
    private static let driftAmplitude = 3.0
    private static let driftPeriod: TimeInterval = 60
    /// The stroke of the innermost ring; each ring outward is fainter by `ringFade`.
    private static let innerRingOpacity = 0.6
    private static let ringFade = 0.8
    /// The rings ripple out on first appearance, one after another.
    private static let rippleDelay: TimeInterval = 0.07
    private static let rippleDuration: TimeInterval = 0.9

    /// The centre of the rings, in global coordinates (where the mark is on screen).
    let center: CGPoint?
    /// The side of the mark, which sets the size of the first ring.
    let markSize: CGFloat
    /// Off for UI automation: XCTest waits for an idle app, and a screen that redraws all the
    /// time never is.
    let drifts: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var origin: CGPoint = .zero
    @State private var appearedAt: Date?
    @State private var shown = false

    public init(center: CGPoint?, markSize: CGFloat, drifts: Bool = true) {
        self.center = center
        self.markSize = markSize
        self.drifts = drifts
    }

    private var isStill: Bool {
        reduceMotion || !drifts
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: isStill)) { timeline in
            Canvas { context, size in
                draw(in: &context, size: size, at: timeline.date)
            }
        }
        .opacity(isStill && !shown ? 0 : 1)
        .animation(.easeOut(duration: 0.6), value: shown)
        .background(
            LinearGradient(
                colors: [BrandPalette.fieldTop, BrandPalette.fieldBottom],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .onGeometryChange(for: CGPoint.self) { proxy in
            proxy.frame(in: .global).origin
        } action: { newOrigin in
            origin = newOrigin
        }
        .onAppear {
            appearedAt = appearedAt ?? .now
            shown = true
        }
        .accessibilityHidden(true)
    }

    private func draw(in context: inout GraphicsContext, size: CGSize, at date: Date) {
        guard let center else {
            return
        }
        let local = CGPoint(x: center.x - origin.x, y: center.y - origin.y)
        drawLight(in: &context, at: local)
        let reach = farthestCorner(from: local, in: size)
        let rings = ringRadii(upTo: reach)
        let drift = isStill ? 0 : driftDegrees(at: date)
        for (index, radius) in rings.enumerated() {
            let rippled = isStill ? 1 : ripple(ring: index, at: date)
            guard rippled > 0 else {
                continue
            }
            let share = Double(index + 1) / Double(rings.count)
            let turn = -Self.turnPerStep.degrees * Double(index + 1) + drift * share
            drawRing(in: &context, center: local, radius: radius, turn: .degrees(turn),
                     opacity: Self.innerRingOpacity * pow(Self.ringFade, Double(index)) * rippled)
        }
    }

    /// The warm light under the mark, a little below its centre as if it rose from the core.
    private func drawLight(in context: inout GraphicsContext, at center: CGPoint) {
        let lightCenter = CGPoint(x: center.x, y: center.y + markSize * 0.12)
        let radius = markSize * 2.2
        let gradient = Gradient(stops: [
            .init(color: BrandPalette.glow.opacity(0.22), location: 0),
            .init(color: BrandPalette.glow.opacity(0.07), location: 0.45),
            .init(color: BrandPalette.glow.opacity(0), location: 1),
        ])
        let bounds = CGRect(x: lightCenter.x - radius, y: lightCenter.y - radius,
                            width: radius * 2, height: radius * 2)
        context.fill(
            Path(ellipseIn: bounds),
            with: .radialGradient(gradient, center: lightCenter, startRadius: 0, endRadius: radius)
        )
    }

    /// One ring: lit along its lower edge like the rims of the mark, dim along its top.
    private func drawRing(
        in context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        turn: Angle,
        opacity: Double
    ) {
        let transform = CGAffineTransform(translationX: center.x, y: center.y)
            .rotated(by: turn.radians)
            .scaledBy(x: radius, y: radius)
        let path = Self.unitSquircle.applying(transform)
        let rim = Gradient(stops: [
            .init(color: BrandPalette.copper.opacity(0.18), location: 0),
            .init(color: BrandPalette.copper.opacity(0.4), location: 0.55),
            .init(color: BrandPalette.copperLit, location: 1),
        ])
        var ring = context
        ring.opacity = opacity
        ring.stroke(
            path,
            with: .linearGradient(
                rim,
                startPoint: CGPoint(x: center.x, y: center.y - radius),
                endPoint: CGPoint(x: center.x, y: center.y + radius)
            ),
            lineWidth: 1
        )
    }

    /// Half-sizes of the rings from the inside out, until one clears the farthest corner.
    private func ringRadii(upTo reach: CGFloat) -> [CGFloat] {
        var radii: [CGFloat] = []
        var radius = markSize / 2 * Self.firstRingScale
        while radius < reach {
            radii.append(radius)
            radius *= Self.ringGrowth
        }
        return radii
    }

    private func farthestCorner(from point: CGPoint, in size: CGSize) -> CGFloat {
        let dx = max(point.x, size.width - point.x)
        let dy = max(point.y, size.height - point.y)
        return max(dx, dy)
    }

    private func driftDegrees(at date: Date) -> Double {
        let phase = date.timeIntervalSinceReferenceDate / Self.driftPeriod * 2 * .pi
        return Self.driftAmplitude * sin(phase)
    }

    /// 0 before the ring's turn in the entrance, rising to 1 with an ease-out.
    private func ripple(ring index: Int, at date: Date) -> Double {
        guard let appearedAt else {
            return 0
        }
        let start = Self.rippleDelay * Double(index)
        let progress = (date.timeIntervalSince(appearedAt) - start) / Self.rippleDuration
        let clamped = min(max(progress, 0), 1)
        return 1 - pow(1 - clamped, 3)
    }

    /// A squircle of half-size 1 around the origin, the shape of the mark's steps.
    private static let unitSquircle: Path = {
        let pointCount = 128
        var path = Path()
        for index in 0..<pointCount {
            let t = Double(index) / Double(pointCount) * 2 * .pi
            let point = CGPoint(x: superellipse(cos(t)), y: superellipse(sin(t)))
            if index == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        path.closeSubpath()
        return path
    }()

    private static func superellipse(_ value: Double) -> Double {
        let sign: Double = value < 0 ? -1 : 1
        return sign * pow(abs(value), 2 / squircleExponent)
    }
}
