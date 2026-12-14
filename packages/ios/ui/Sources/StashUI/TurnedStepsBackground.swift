import SwiftUI

/// The mark's turned steps carried on outward: a few hairline squircles around a point (the
/// mark's centre), each a fixed share larger than the one inside it and turned 7° further, as
/// the steps of the mark are. Their faint copper fades to nothing outward and below the mark,
/// so what stands under it does on clean slate; the field is dark slate with a barely lighter
/// patch behind the mark, and no coloured light. The rings ripple out on
/// appearance and then drift a few degrees back and forth over a minute; with Reduce Motion, or
/// when `drifts` is off, they only fade in and stand still.
///
/// The screen that shows it can play with the rings: `dial` turns them (the inner rings most,
/// like a well wound from its core), `touchRippleStartedAt` sends a wave of light outward through
/// them, and `collapseStartedAt` draws them down into the core, for the moment the screen leaves.
public struct TurnedStepsBackground: View {
    /// The turn between two neighbouring steps, as in the mark.
    private static let turnPerStep: Angle = .degrees(7)
    /// The squircle exponent of the mark's steps (`n` in `|x|ⁿ + |y|ⁿ = 1`).
    private static let squircleExponent = 4.6
    /// Enough rings to reach past the screen's edges around a mark in the upper half.
    private static let ringCount = 6
    /// The first ring's half-size, as a share of the mark's half-size: one step out from its edge.
    private static let firstRingScale = 1.4
    /// Each ring is this much larger than the one inside it, so the gaps grow evenly outward,
    /// like the steps of a well seen from above.
    private static let ringGrowth = 1.36
    /// The copper of the innermost ring; the rings fade from it to nothing at the outermost, by
    /// a curve steep enough that the rings behind the headline are barely there.
    private static let innerRingOpacity = 0.5
    private static let fadeExponent = 2.5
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
    private static let entranceDelay: TimeInterval = 0.09
    private static let entranceDuration: TimeInterval = 1.1
    /// How much less each ring outward follows the dial than the one inside it.
    private static let dialFollow = 0.85
    /// A touch ripple crosses every ring in this time, as a wave about one ring wide that lights
    /// each ring as it passes and, with motion, pushes it out a little.
    public static let touchRippleDuration: TimeInterval = 0.8
    private static let touchRippleWidth = 0.7
    private static let touchRippleBrightening = 2.5
    private static let touchRipplePush: CGFloat = 0.07
    /// How long the rings take to sink into the core.
    public static let collapseDuration: TimeInterval = 0.5
    /// Collapsed, every ring has the size of the mark's core, as a share of the mark's side.
    private static let collapsedScale: CGFloat = 0.1
    /// Sinking, the rings wind one more step each, and brighten before they go out in the core.
    private static let collapseBrightening = 1.5

    /// The centre of the rings, in global coordinates (where the mark is on screen).
    let center: CGPoint?
    /// The side of the mark, which sets the size of the first ring.
    let markSize: CGFloat
    /// Off for UI automation: XCTest waits for an idle app, and a screen that redraws all the
    /// time never is.
    let drifts: Bool
    /// The dial's turn in degrees, added to the innermost ring and less to each one outward.
    let dial: Double
    /// When the last touch ripple started; `nil` when none is running.
    let touchRippleStartedAt: Date?
    /// When the rings started to sink into the core; `nil` at rest.
    let collapseStartedAt: Date?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale
    @State private var origin: CGPoint = .zero
    @State private var appearedAt: Date?
    @State private var shown = false

    public init(
        center: CGPoint?,
        markSize: CGFloat,
        drifts: Bool = true,
        dial: Double = 0,
        touchRippleStartedAt: Date? = nil,
        collapseStartedAt: Date? = nil
    ) {
        self.center = center
        self.markSize = markSize
        self.drifts = drifts
        self.dial = dial
        self.touchRippleStartedAt = touchRippleStartedAt
        self.collapseStartedAt = collapseStartedAt
    }

    private var isStill: Bool {
        reduceMotion || !drifts
    }

    /// The timeline runs while the rings drift, a touch ripple crosses them or they sink. A
    /// still screen otherwise draws only when `dial` changes.
    private var isPaused: Bool {
        isStill && touchRippleStartedAt == nil && collapseStartedAt == nil
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 120, paused: isPaused)) { timeline in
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
        let sink = sinkProgress(at: date)
        for (index, radius) in radii.enumerated() {
            let entered = isStill ? 1 : entrance(ring: index, at: date)
            guard entered > 0 else {
                continue
            }
            let wave = touchWave(ring: index, of: radii.count, at: date)
            let steps = Double(index + 1)
            let share = steps / Double(radii.count)
            let turn = -Self.turnPerStep.degrees * steps
                + drift * share
                + dial * pow(Self.dialFollow, Double(index))
                - Self.turnPerStep.degrees * steps * sink
            let fade = pow(1 - Double(index) / Double(radii.count), Self.fadeExponent)
            let opacity = Self.innerRingOpacity * fade * entered
                * (1 + Self.touchRippleBrightening * wave)
                * collapseLight(sink)
            drawRing(in: &context, center: center,
                     radius: ringRadius(radius, wave: wave, sink: sink), turn: .degrees(turn),
                     opacity: min(opacity, 1))
        }
    }

    /// A ring's size with a touch wave pushing it out and the collapse drawing it into the core.
    private func ringRadius(_ radius: CGFloat, wave: Double, sink: Double) -> CGFloat {
        let push = reduceMotion ? 1 : 1 + Self.touchRipplePush * CGFloat(wave)
        let core = markSize * Self.collapsedScale
        return (radius * push) + (core - radius * push) * CGFloat(sink)
    }

    /// How far the rings have sunk, eased in, so they start slowly and fall the last part fast.
    private func sinkProgress(at date: Date) -> Double {
        guard let collapseStartedAt else {
            return 0
        }
        let progress = date.timeIntervalSince(collapseStartedAt) / Self.collapseDuration
        let clamped = min(max(progress, 0), 1)
        return clamped * clamped
    }

    /// While sinking the rings brighten, then go out as they reach the core.
    private func collapseLight(_ sink: Double) -> Double {
        let goingOut = max(0, (sink - 0.8) / 0.2)
        return (1 + Self.collapseBrightening * sink) * (1 - goingOut)
    }

    /// How strongly the touch wave lights a ring now: 1 where its front is, falling off over
    /// about one ring either side, 0 with no ripple running.
    private func touchWave(ring index: Int, of count: Int, at date: Date) -> Double {
        guard let touchRippleStartedAt else {
            return 0
        }
        let progress = date.timeIntervalSince(touchRippleStartedAt) / Self.touchRippleDuration
        guard progress >= 0, progress <= 1 else {
            return 0
        }
        let front = progress * Double(count + 1) - 0.5
        let distance = Double(index) - front
        return exp(-(distance * distance) / Self.touchRippleWidth)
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
        let first = markSize / 2 * Self.firstRingScale
        return (0..<Self.ringCount).map { index in
            first * pow(Self.ringGrowth, CGFloat(index))
        }
    }

    private func driftDegrees(at date: Date) -> Double {
        let phase = date.timeIntervalSinceReferenceDate / Self.driftPeriod * 2 * .pi
        return Self.driftAmplitude * sin(phase)
    }

    /// 0 before the ring's turn in the entrance, rising to 1 with an ease-out.
    private func entrance(ring index: Int, at date: Date) -> Double {
        guard let appearedAt else {
            return 0
        }
        let start = Self.entranceDelay * Double(index)
        let progress = (date.timeIntervalSince(appearedAt) - start) / Self.entranceDuration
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
