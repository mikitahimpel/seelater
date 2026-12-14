import SwiftUI

/// The app's one cover for a link or a site without a picture: the mark's turned squircle steps
/// as thin copper hairlines on dark slate, falling toward a small lit core. Pass the site's host
/// as the seed: it turns, shifts and scales the steps, so sites differ and all of them belong
/// together. A finished look, not a "missing" state: no symbol, no letter. It fills its frame and
/// reads from a 28 pt favicon to a full-width header.
public struct LinkCover: View {
    let seed: String

    public init(seed: String) {
        self.seed = seed
    }

    public var body: some View {
        Canvas(opaque: true, rendersAsynchronously: false) { context, size in
            CoverDrawing(seed: seed, size: size).draw(in: &context)
        }
        .accessibilityHidden(true)
    }
}

public extension View {
    /// A cover's rim: a faint light edge, so a dark cover keeps its shape on a black screen.
    /// Clip the view to `shape` first.
    func coverRim(_ shape: some InsettableShape) -> some View {
        overlay {
            shape.strokeBorder(.white.opacity(0.08), lineWidth: 0.5)
        }
    }
}

/// One cover's geometry, worked out from the seed and the size it fills.
struct CoverDrawing {
    /// Below this side (a favicon) more than three steps run together.
    private static let tinySide: CGFloat = 36
    /// Below this side (a row's thumbnail) more than five steps read as noise.
    private static let smallSide: CGFloat = 96
    /// The outermost step is a little larger than the frame, so its corners are cut off and the
    /// cover has no frame inside its frame.
    private static let outerOvershoot: CGFloat = 1.12
    /// The corner radius of a step as a share of its side, close to the mark's.
    private static let cornerShare: CGFloat = 0.3
    /// The innermost step's side as a multiple of the core's: room for the core's light.
    private static let innerStep: CGFloat = 2.4
    /// Each step's dimming of what is inside it: the field sinks toward the core.
    private static let stepShade: Double = 0.1
    /// The outermost hairline's opacity; small covers need more to show their steps at all.
    private static let outerWarmth: Double = 0.14
    private static let smallOuterWarmth: Double = 0.26

    private let size: CGSize
    private let field: CoverPalette.Field
    private let stepCount: Int
    /// The outermost step's turn, in degrees.
    private let tilt: Double
    /// Degrees each step turns past the one around it.
    private let turn: Double
    private let focus: CGPoint
    private let coreSide: CGFloat

    init(seed: String, size: CGSize) {
        var random = SeededRandom(seed: seed)
        let side = min(size.width, size.height)
        self.size = size
        field = CoverPalette.fields[random.index(CoverPalette.fields.count)]
        stepCount = Self.stepCount(side: side, random: &random)
        tilt = random.value(in: -14...14)
        turn = random.value(in: 1.5...4.5) * (random.bool() ? 1 : -1)
        // A wide cover lets the core wander further sideways than a square one.
        let sideways = size.width > size.height * 1.2 ? 0.2 : 0.1
        focus = CGPoint(
            x: size.width * (0.5 + random.value(in: -sideways...sideways)),
            y: size.height * (0.5 + random.value(in: -0.1...0.1))
        )
        coreSide = side * random.value(in: Self.coreShare(side: side))
    }

    private static func stepCount(side: CGFloat, random: inout SeededRandom) -> Int {
        if side < tinySide {
            return 3
        }
        if side < smallSide {
            return 4 + random.index(2)
        }
        return 6 + random.index(3)
    }

    /// The core's side as a share of the cover's: larger on small covers, where a small core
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
            // Even spacing, as the mark's steps are.
            let side = outerSide + (innerSide - outerSide) * progress
            drawStep(
                in: &context,
                side: side,
                center: center(at: progress),
                rotation: .degrees(tilt + turn * Double(step)),
                progress: progress
            )
        }
        drawCore(in: &context)
    }

    /// Lighter slate at the edges, darker toward the core: the cover has a bottom.
    private func drawField(in context: inout GraphicsContext) {
        let frame = Path(CGRect(origin: .zero, size: size))
        let reach = hypot(size.width, size.height) * 0.65
        context.fill(
            frame,
            with: .radialGradient(
                Gradient(colors: [field.deep.color, field.edge.color]),
                center: focus,
                startRadius: 0,
                endRadius: reach
            )
        )
    }

    /// Outer steps sit on the frame's middle; inner ones drift toward the core.
    private func center(at progress: Double) -> CGPoint {
        let middle = CGPoint(x: size.width / 2, y: size.height / 2)
        return CGPoint(
            x: middle.x + (focus.x - middle.x) * progress,
            y: middle.y + (focus.y - middle.y) * progress
        )
    }

    private func drawStep(
        in context: inout GraphicsContext,
        side: CGFloat,
        center: CGPoint,
        rotation: Angle,
        progress: Double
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
        let coverSide = min(size.width, size.height)
        let outer = coverSide < Self.smallSide ? Self.smallOuterWarmth : Self.outerWarmth
        let warmth = outer + (0.6 - outer) * progress * progress
        let width = max(0.5, coverSide * 0.0035)
        step.stroke(
            shape,
            with: .color(CoverPalette.copper.color.opacity(warmth)),
            lineWidth: width
        )
    }

    /// The core is lit from within, like the mark's: a warm soft centre falling off to copper at
    /// its edge, with a faint light on the step around it. The light stays inside the cover's
    /// innermost step; it never washes over the field.
    private func drawCore(in context: inout GraphicsContext) {
        let halo = Path(
            ellipseIn: CGRect(
                x: focus.x - coreSide * 1.2,
                y: focus.y - coreSide * 1.2,
                width: coreSide * 2.4,
                height: coreSide * 2.4
            )
        )
        context.fill(
            halo,
            with: .radialGradient(
                Gradient(colors: [
                    CoverPalette.copper.color.opacity(0.3),
                    CoverPalette.copper.color.opacity(0),
                ]),
                center: focus,
                startRadius: coreSide * 0.4,
                endRadius: coreSide * 1.2
            )
        )
        var core = context
        core.translateBy(x: focus.x, y: focus.y)
        core.rotate(by: .degrees(tilt + turn * Double(stepCount)))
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
                    .init(color: CoverPalette.coreLight.color, location: 0),
                    .init(color: CoverPalette.copperBright.color, location: 0.5),
                    .init(color: CoverPalette.copper.color, location: 1),
                ]),
                center: CGPoint(x: 0, y: -coreSide * 0.08),
                startRadius: 0,
                endRadius: coreSide * 0.72
            )
        )
    }
}

/// The mark's colours: dark slate fields and one copper.
enum CoverPalette {
    /// A slate field: `deep` under the core, `edge` at the cover's sides.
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

#Preview("Covers") {
    let hosts = [
        "example.com",
        "video.example.org",
        "code.example.net",
        "app.example.org",
        "maps.example.org",
        "docs.example.com",
    ]
    ScrollView {
        VStack(spacing: 16) {
            LinkCover(seed: hosts[0])
                .aspectRatio(4 / 3, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 28, style: .continuous))
            HStack {
                ForEach(hosts, id: \.self) { host in
                    LinkCover(seed: host)
                        .frame(width: 44, height: 44)
                        .clipShape(.rect(cornerRadius: 10, style: .continuous))
                }
            }
        }
        .padding()
    }
}
