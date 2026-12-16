import SwiftUI

public struct TurnedStepsBackground: View {
    private static let turnPerStep: Angle = .degrees(7)
    private static let squircleExponent = 4.6
    private static let ringCount = 6
    private static let firstRingScale = 1.4
    private static let ringGrowth = 1.36
    private static let innerRingOpacity = 0.5
    private static let fadeExponent = 2.5
    private static let fadeStartScale: CGFloat = 0.35
    private static let fadeEndScale: CGFloat = 0.9
    private static let hairlinePixels: CGFloat = 2
    private static let liftOpacity = 0.035
    private static let liftRadiusScale: CGFloat = 2.6
    private static let driftAmplitude = 3.0
    private static let driftPeriod: TimeInterval = 60
    private static let entranceDelay: TimeInterval = 0.09
    private static let entranceDuration: TimeInterval = 1.1
    private static let dialFollow = 0.85
    public static let touchRippleDuration: TimeInterval = 0.8
    private static let touchRippleWidth = 0.7
    private static let touchRippleBrightening = 2.5
    private static let touchRipplePush: CGFloat = 0.07
    public static let collapseDuration: TimeInterval = 0.5
    private static let collapsedScale: CGFloat = 0.1
    private static let collapseBrightening = 1.5

    let center: CGPoint?
    let markSize: CGFloat
    let drifts: Bool
    let dial: Double
    let touchRippleStartedAt: Date?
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

    private func ringRadius(_ radius: CGFloat, wave: Double, sink: Double) -> CGFloat {
        let push = reduceMotion ? 1 : 1 + Self.touchRipplePush * CGFloat(wave)
        let core = markSize * Self.collapsedScale
        return (radius * push) + (core - radius * push) * CGFloat(sink)
    }

    private func sinkProgress(at date: Date) -> Double {
        guard let collapseStartedAt else {
            return 0
        }
        let progress = date.timeIntervalSince(collapseStartedAt) / Self.collapseDuration
        let clamped = min(max(progress, 0), 1)
        return clamped * clamped
    }

    private func collapseLight(_ sink: Double) -> Double {
        let goingOut = max(0, (sink - 0.8) / 0.2)
        return (1 + Self.collapseBrightening * sink) * (1 - goingOut)
    }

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

    private func entrance(ring index: Int, at date: Date) -> Double {
        guard let appearedAt else {
            return 0
        }
        let start = Self.entranceDelay * Double(index)
        let progress = (date.timeIntervalSince(appearedAt) - start) / Self.entranceDuration
        let clamped = min(max(progress, 0), 1)
        return 1 - pow(1 - clamped, 3)
    }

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
