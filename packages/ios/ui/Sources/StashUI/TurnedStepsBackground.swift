import SwiftUI

/// The mark's turned steps carried on outward: a few hairline squircles around a point (the
/// mark's centre), each a fixed share larger than the one inside it and turned 7° further, as
/// the steps of the mark are. Their faint copper fades to nothing outward and below the mark,
/// so what stands under it does on clean slate; the field is dark slate with a barely lighter
/// patch behind the mark, and no coloured light. The rings ripple out on
/// appearance and then drift a few degrees back and forth over a minute; with Reduce Motion, or
/// when `drifts` is off, they only fade in and stand still.
public struct TurnedStepsBackground: View {
    /// The turn between two neighbouring steps, as in the mark.
    private static let turnPerStep: Angle = .degrees(7)
    /// The squircle exponent of the mark's steps (`n` in `|x|ⁿ + |y|ⁿ = 1`).
    private static let squircleExponent = 4.6
    /// Enough rings to reach the screen's nearest edge around a mark on a phone.
    private static let ringCount = 5
    /// One geometric progression from the mark's own edge: ring `k` (from 1) has the half-size
    /// of the mark times `ringGrowth^k`, so every gap is this much wider than the one inside it,
    /// the first one included, like the steps of a well seen from above.
    private static let ringGrowth = 1.3
    /// The copper of the innermost ring; each ring outward is a step fainter.
    private static let innerRingOpacity = 0.45
    /// Outward the rings fade from full, at this many mark half-sizes from its centre, to nothing
    /// at the screen's nearest edge, so no ring is cut off by an edge or a corner.
    private static let edgeFadeStartScale: CGFloat = 1.8
    /// Below the mark the rings fade out between these two depths under its centre (as shares
    /// of its side): from about its lower edge to about where words under it would start.
    private static let fadeStartScale: CGFloat = 0.35
    private static let fadeEndScale: CGFloat = 0.9
    /// A hairline: two device pixels wide.
    private static let hairlinePixels: CGFloat = 2
    /// The patch of slightly lighter slate behind the mark: neutral, never a coloured glow.
    private static let liftOpacity = 0.035
    private static let liftRadiusScale: CGFloat = 2.6
    /// How far the drift turns the outermost ring, and how long one swing back and forth takes.
    /// One cycle a minute is far slower than the loops that make people queasy (about 5 s).
    private static let driftAmplitude = 3.0
    private static let driftPeriod: TimeInterval = 60
    /// The rings ripple out on first appearance, one after another.
    private static let rippleDelay: TimeInterval = 0.09
    private static let rippleDuration: TimeInterval = 1.1

    /// The centre of the rings, in global coordinates (where the mark is on screen).
    let center: CGPoint?
    /// The side of the mark, which sets the size of the first ring.
    let markSize: CGFloat
    /// Off for UI automation: XCTest waits for an idle app, and a screen that redraws all the
    /// time never is.
    let drifts: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale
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
        drawLift(in: &context, at: local)
        let drift = isStill ? 0 : driftDegrees(at: date)
        context.drawLayer { layer in
            drawRings(in: &layer, center: local, drift: drift, at: date)
            fadeTowardEdges(in: &layer, center: local, size: size)
            fadeBelowMark(in: &layer, center: local, size: size)
        }
    }

    private func drawRings(
        in context: inout GraphicsContext,
        center: CGPoint,
        drift: Double,
        at date: Date
    ) {
        let radii = ringRadii()
        for (index, radius) in radii.enumerated() {
            let rippled = isStill ? 1 : ripple(ring: index, at: date)
            guard rippled > 0 else {
                continue
            }
            let share = Double(index + 1) / Double(radii.count)
            let turn = -Self.turnPerStep.degrees * Double(index + 1) + drift * share
            let fade = 1 - Double(index) / Double(radii.count)
            drawRing(in: &context, center: center, radius: radius, turn: .degrees(turn),
                     opacity: Self.innerRingOpacity * fade * rippled)
        }
    }

    /// Fades the rings out with their distance from the mark, to nothing before the nearest edge.
    private func fadeTowardEdges(in context: inout GraphicsContext, center: CGPoint, size: CGSize) {
        let nearestEdge = min(center.x, size.width - center.x, center.y)
        let fadeStart = markSize / 2 * Self.edgeFadeStartScale
        let fadeEnd = max(nearestEdge, fadeStart + 1)
        context.blendMode = .destinationIn
        context.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .radialGradient(
                Gradient(colors: [.black, .clear]),
                center: center,
                startRadius: fadeStart,
                endRadius: fadeEnd
            )
        )
    }

    /// Erases the rings from just under the mark downward, so whatever sits below it (a headline,
    /// buttons) stands on clean slate and no line runs through a letter.
    private func fadeBelowMark(in context: inout GraphicsContext, center: CGPoint, size: CGSize) {
        let fadeStart = center.y + markSize * Self.fadeStartScale
        let fadeEnd = center.y + markSize * Self.fadeEndScale
        context.blendMode = .destinationIn
        context.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .linearGradient(
                Gradient(colors: [.black, .clear]),
                startPoint: CGPoint(x: 0, y: fadeStart),
                endPoint: CGPoint(x: 0, y: fadeEnd)
            )
        )
    }

    /// A barely lighter slate behind the mark, so the field is not flat.
    private func drawLift(in context: inout GraphicsContext, at center: CGPoint) {
        let radius = markSize * Self.liftRadiusScale
        let gradient = Gradient(colors: [.white.opacity(Self.liftOpacity), .white.opacity(0)])
        let bounds = CGRect(x: center.x - radius, y: center.y - radius,
                            width: radius * 2, height: radius * 2)
        context.fill(
            Path(ellipseIn: bounds),
            with: .radialGradient(gradient, center: center, startRadius: 0, endRadius: radius)
        )
    }

    /// One ring: a uniform copper hairline in the shape of the mark's steps.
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
        context.stroke(
            path,
            with: .color(BrandPalette.copper.opacity(opacity)),
            lineWidth: Self.hairlinePixels / displayScale
        )
    }

    /// Half-sizes of the rings from the inside out.
    private func ringRadii() -> [CGFloat] {
        let markHalfSize = markSize / 2
        return (1...Self.ringCount).map { step in
            markHalfSize * pow(Self.ringGrowth, CGFloat(step))
        }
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

    /// A squircle of half-size 1 around the origin, the shape of the mark's steps. Dense enough
    /// that its straight pieces never show, even on the largest ring.
    private static let unitSquircle: Path = {
        let pointCount = 360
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
