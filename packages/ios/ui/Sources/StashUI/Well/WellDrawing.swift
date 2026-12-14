import SwiftUI

/// How a well stands at one moment: everything that moves it, on top of its seeded shape.
/// Every motion in the kit (scroll, tilt, press, ripple, a pull) is a change of pose, so they
/// combine and can be interrupted at any frame.
public struct WellPose: Equatable, Sendable {
    /// Extra degrees on top of the seeded turn. The innermost step turns by all of it, the
    /// outermost by a share, so the well winds and unwinds rather than spinning as one plate.
    public var turn: Double
    /// 0 at rest, 1 pressed: the steps pull toward the core.
    public var tighten: Double
    /// 0 to 1: how brightly the core burns.
    public var glow: Double
    /// -1 to 1 on each axis: the inner steps slide this way, for tilt parallax.
    public var shift: CGSize
    /// 0 to 1 while a ripple travels from the core out through the steps, nil otherwise.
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

    /// A well at rest.
    public static let rest = WellPose()
}

/// One well's geometry, worked out from the seed, the size it fills and its pose.
struct WellDrawing {
    /// The mark turns each step 7° past the one around it; every well does.
    static let turnPerStep: Double = 7
    /// Below this side (a favicon) more than three steps run together.
    private static let tinySide: CGFloat = 36
    /// Below this side (a row's thumbnail) more than five steps read as noise.
    private static let smallSide: CGFloat = 96
    /// The outermost step is a little larger than the frame, so its corners are cut off and the
    /// well has no frame inside its frame.
    private static let outerOvershoot: CGFloat = 1.12
    /// The corner radius of a step as a share of its side, close to the mark's.
    private static let cornerShare: CGFloat = 0.3
    /// The innermost step's side as a multiple of the core's: room for the core's light.
    private static let innerStep: CGFloat = 2.4
    /// Each step's dimming of what is inside it: the field sinks toward the core.
    private static let stepShade: Double = 0.1
    /// The outermost hairline's opacity; small wells need more to show their steps at all.
    private static let outerWarmth: Double = 0.14
    private static let smallOuterWarmth: Double = 0.26
    /// How far a full press pulls the outer steps in, as a share of their side.
    private static let pressPull: Double = 0.07
    /// How far a full tilt slides the innermost step, as a share of the well's side.
    private static let tiltReach: Double = 0.05

    private let size: CGSize
    private let pose: WellPose
    private let field: WellPalette.Field
    private let stepCount: Int
    /// The outermost step's turn, in degrees.
    private let tilt: Double
    /// +1 or -1: which way the steps wind.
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
        // A wide well lets the core wander further sideways than a square one.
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

    /// The core's side as a share of the well's: larger on small wells, where a small core
    /// would shrink to a speck.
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
            // Even spacing, as the mark's steps are; a press pulls the outer ones in.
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

    /// The seeded turn of this step, plus its share of the pose's turn.
    private func rotation(ofStep step: Int, progress: Double) -> Double {
        let seeded = tilt + direction * Self.turnPerStep * Double(step)
        let posed = direction * pose.turn * (0.25 + 0.75 * progress)
        return seeded + posed
    }

    /// 0 to 1: how much the ripple lifts the step at `progress` (1 is the innermost) now.
    private func rippleLift(at progress: Double) -> Double {
        guard let ripple = pose.ripple else {
            return 0
        }
        // The wave starts at the core and travels out, fading as it goes.
        let distance = (1 - progress) - ripple
        return exp(-(distance * distance) / 0.03) * (1 - ripple)
    }

    /// Lighter slate at the edges, darker toward the core: the well has a bottom.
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

    /// Outer steps sit on the frame's middle; inner ones drift toward the core, and further
    /// with tilt.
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
        // The hairlines warm and brighten toward the core, as the mark's rims catch its light.
        let wellSide = min(size.width, size.height)
        let outer = wellSide < Self.smallSide ? Self.smallOuterWarmth : Self.outerWarmth
        let warmth = outer + (0.6 - outer) * progress * progress + 0.4 * wave
        let width = max(0.5, wellSide * 0.0035)
        let warm = WellPalette.copper.color.opacity(min(warmth, 0.95))
        step.stroke(shape, with: .color(warm), lineWidth: width)
    }

    /// The core is lit from within, like the mark's: a warm soft centre falling off to copper at
    /// its edge, with a faint light on the step around it. The light stays inside the
    /// innermost step; it never washes over the field.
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

/// The mark's colours: dark slate fields and one copper.
enum WellPalette {
    /// A slate field: `deep` under the core, `edge` at the well's sides.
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

/// A colour as three channels.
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

/// A well drawn in a Canvas, whose pose SwiftUI can animate: a press, a glow or a turn set
/// inside `withAnimation` springs from the frame on screen, so it can be interrupted.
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
