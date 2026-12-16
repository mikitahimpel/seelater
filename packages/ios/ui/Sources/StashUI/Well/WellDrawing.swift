import SwiftUI

public struct WellPose: Equatable, Sendable {
    public var turn: Double
    public var tighten: Double
    public var glow: Double
    public var shift: CGSize
    public var ripple: Double?

    public init(
        turn: Double = 0,
        tighten: Double = 0,
        glow: Double = 0.5,
        shift: CGSize = .zero,
        ripple: Double? = nil
    ) {
        self.turn = turn
        self.tighten = tighten
        self.glow = glow
        self.shift = shift
        self.ripple = ripple
    }

    public static let rest = WellPose()
}

struct WellDrawing {
    static let turnPerStep: Double = 7
    private static let tinySide: CGFloat = 36
    private static let smallSide: CGFloat = 96
    private static let outerOvershoot: CGFloat = 1.12
    private static let cornerShare: CGFloat = 0.3
    private static let innerStep: CGFloat = 2.4
    private static let stepShade: Double = 0.1
    private static let outerWarmth: Double = 0.14
    private static let smallOuterWarmth: Double = 0.26
    private static let pressPull: Double = 0.07
    private static let tiltReach: Double = 0.05

    private let size: CGSize
    private let pose: WellPose
    private let field: WellPalette.Field
    private let stepCount: Int
    private let tilt: Double
    private let direction: Double
    private let focus: CGPoint
    private let coreSide: CGFloat

    init(seed: String, size: CGSize, pose: WellPose = .rest, steps: Int? = nil) {
        var random = SeededRandom(seed: seed)
        let side = min(size.width, size.height)
        self.size = size
        self.pose = pose
        field = WellPalette.fields[random.index(WellPalette.fields.count)]
        let seededSteps = Self.seededStepCount(side: side, random: &random)
        stepCount = steps ?? seededSteps
        tilt = random.value(in: -14...14)
        direction = random.bool() ? 1 : -1
        let sideways = size.width > size.height * 1.2 ? 0.2 : 0.1
        focus = CGPoint(
            x: size.width * (0.5 + random.value(in: -sideways...sideways)),
            y: size.height * (0.5 + random.value(in: -0.1...0.1))
        )
        coreSide = side * random.value(in: Self.coreShare(side: side))
    }

    private static func seededStepCount(side: CGFloat, random: inout SeededRandom) -> Int {
        if side < tinySide {
            return 3
        }
        if side < smallSide {
            return 4 + random.index(2)
        }
        return 6 + random.index(3)
    }

    private static func coreShare(side: CGFloat) -> ClosedRange<Double> {
        if side < tinySide {
            return 0.2...0.24
        }
        if side < smallSide {
            return 0.14...0.18
        }
        return 0.09...0.13
    }

    func draw(in context: inout GraphicsContext) {
        drawField(in: &context)
        let outerSide = max(size.width, size.height) * Self.outerOvershoot
        let innerSide = coreSide * Self.innerStep
        for step in 0..<stepCount {
            let progress = stepCount == 1 ? 1 : Double(step) / Double(stepCount - 1)
            let evenSide = outerSide + (innerSide - outerSide) * progress
            let pressed = evenSide * (1 - Self.pressPull * pose.tighten * (1 - progress))
            let wave = rippleLift(at: progress)
            drawStep(
                in: &context,
                side: pressed * (1 + 0.06 * wave),
                center: center(at: progress),
                rotation: .degrees(rotation(ofStep: step, progress: progress)),
                progress: progress,
                wave: wave
            )
        }
        drawCore(in: &context)
    }

    private func rotation(ofStep step: Int, progress: Double) -> Double {
        let seeded = tilt + direction * Self.turnPerStep * Double(step)
        let posed = direction * pose.turn * (0.25 + 0.75 * progress)
        return seeded + posed
    }

    private func rippleLift(at progress: Double) -> Double {
        guard let ripple = pose.ripple else {
            return 0
        }
        let distance = (1 - progress) - ripple
        return exp(-(distance * distance) / 0.03) * (1 - ripple)
    }

    private func drawField(in context: inout GraphicsContext) {
        let frame = Path(CGRect(origin: .zero, size: size))
        let reach = hypot(size.width, size.height) * 0.65
        context.fill(
            frame,
            with: .radialGradient(
                Gradient(colors: [field.deep.color, field.edge.color]),
                center: coreCenter,
                startRadius: 0,
                endRadius: reach
            )
        )
    }

    private var coreCenter: CGPoint {
        center(at: 1)
    }

    private func center(at progress: Double) -> CGPoint {
        let middle = CGPoint(x: size.width / 2, y: size.height / 2)
        let reach = min(size.width, size.height) * Self.tiltReach * progress
        return CGPoint(
            x: middle.x + (focus.x - middle.x) * progress + pose.shift.width * reach,
            y: middle.y + (focus.y - middle.y) * progress + pose.shift.height * reach
        )
    }

    private func drawStep(
        in context: inout GraphicsContext,
        side: CGFloat,
        center: CGPoint,
        rotation: Angle,
        progress: Double,
        wave: Double
    ) {
        var step = context
        step.translateBy(x: center.x, y: center.y)
        step.rotate(by: rotation)
        let rect = CGRect(x: -side / 2, y: -side / 2, width: side, height: side)
        let shape = Path(
            roundedRect: rect,
            cornerRadius: side * Self.cornerShare,
            style: .continuous
        )
        step.fill(shape, with: .color(.black.opacity(Self.stepShade)))
        let wellSide = min(size.width, size.height)
        let outer = wellSide < Self.smallSide ? Self.smallOuterWarmth : Self.outerWarmth
        let warmth = outer + (0.6 - outer) * progress * progress + 0.4 * wave
        let width = max(0.5, wellSide * 0.0035)
        let warm = WellPalette.copper.color.opacity(min(warmth, 0.95))
        step.stroke(shape, with: .color(warm), lineWidth: width)
    }

    private func drawCore(in context: inout GraphicsContext) {
        let center = coreCenter
        let glow = min(max(pose.glow, 0), 1)
        let haloRadius = coreSide * (1.1 + 0.25 * glow)
        let halo = Path(
            ellipseIn: CGRect(
                x: center.x - haloRadius,
                y: center.y - haloRadius,
                width: haloRadius * 2,
                height: haloRadius * 2
            )
        )
        context.fill(
            halo,
            with: .radialGradient(
                Gradient(colors: [
                    WellPalette.copper.color.opacity(0.15 + 0.3 * glow),
                    WellPalette.copper.color.opacity(0),
                ]),
                center: center,
                startRadius: coreSide * 0.4,
                endRadius: haloRadius
            )
        )
        var core = context
        core.translateBy(x: center.x, y: center.y)
        let coreTurn = rotation(ofStep: stepCount, progress: 1)
        core.rotate(by: .degrees(coreTurn))
        let rect = CGRect(x: -coreSide / 2, y: -coreSide / 2, width: coreSide, height: coreSide)
        let shape = Path(
            roundedRect: rect,
            cornerRadius: coreSide * Self.cornerShare,
            style: .continuous
        )
        core.fill(
            shape,
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: WellPalette.coreLight.color, location: 0),
                    .init(color: WellPalette.copperBright.color, location: 0.3 + 0.3 * glow),
                    .init(color: WellPalette.copper.color, location: 1),
                ]),
                center: CGPoint(x: 0, y: -coreSide * 0.08),
                startRadius: 0,
                endRadius: coreSide * (0.6 + 0.2 * glow)
            )
        )
    }
}

enum WellPalette {
    struct Field {
        let deep: RGB
        let edge: RGB
    }

    static let fields = [
        Field(deep: RGB(0x141518), edge: RGB(0x202126)),
        Field(deep: RGB(0x131417), edge: RGB(0x1E1F24)),
        Field(deep: RGB(0x151619), edge: RGB(0x222327)),
        Field(deep: RGB(0x141416), edge: RGB(0x211F21)),
    ]
    static let copper = RGB(0xD9692E)
    static let copperBright = RGB(0xF0894C)
    static let coreLight = RGB(0xFFD9B8)
}

struct RGB {
    let red: Double
    let green: Double
    let blue: Double

    init(_ hex: UInt32) {
        red = Double((hex >> 16) & 0xFF) / 255
        green = Double((hex >> 8) & 0xFF) / 255
        blue = Double(hex & 0xFF) / 255
    }

    var color: Color {
        Color(red: red, green: green, blue: blue)
    }
}

struct WellCanvas: View, Animatable {
    let seed: String
    let steps: Int?
    var pose: WellPose

    nonisolated var animatableData: AnimatablePair<
        AnimatablePair<Double, Double>, AnimatablePair<Double, AnimatablePair<Double, Double>>
    > {
        get {
            AnimatablePair(
                AnimatablePair(pose.turn, pose.tighten),
                AnimatablePair(
                    pose.glow,
                    AnimatablePair(Double(pose.shift.width), Double(pose.shift.height))
                )
            )
        }
        set {
            pose.turn = newValue.first.first
            pose.tighten = newValue.first.second
            pose.glow = newValue.second.first
            pose.shift = CGSize(
                width: newValue.second.second.first,
                height: newValue.second.second.second
            )
        }
    }

    var body: some View {
        let pose = pose
        Canvas(opaque: true, rendersAsynchronously: false) { context, size in
            WellDrawing(seed: seed, size: size, pose: pose, steps: steps).draw(in: &context)
        }
        .accessibilityHidden(true)
    }
}
