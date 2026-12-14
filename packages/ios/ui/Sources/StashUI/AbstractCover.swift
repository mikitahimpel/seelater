import SwiftUI

/// The cover of a link or a site without a picture: the app mark's turned squircle steps in dark
/// slate around a small copper core. The seed (a url or a host) picks the turn, the depth, where
/// the core sits and the slate, so every link gets its own cover and all of them belong together.
/// It is a finished look, not a "missing" state: no symbol, no letter.
public struct AbstractCover: View {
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

/// One cover's geometry, worked out from the seed and the size it fills.
struct CoverDrawing {
    /// Below this side a cover has room for only two steps before they blur into one.
    private static let tinySide: CGFloat = 32
    /// Below this side (a row's thumbnail) more than four steps read as noise.
    private static let smallSide: CGFloat = 96
    /// The outermost step is a little larger than the frame, so its corners are cut off and the
    /// cover has no frame inside its frame.
    private static let outerOvershoot: CGFloat = 1.08
    /// The corner radius of a step as a share of its side, close to the mark's.
    private static let cornerShare: CGFloat = 0.3
    /// How much darker the innermost step is than the base: depth toward the core.
    private static let innerDarkening: Double = 0.6
    /// How much lighter the top of a step is than its bottom: light from above, as on the mark.
    private static let topLight: Double = 0.06
    /// The darkest slate the steps fall toward.
    private static let deep = RGB(0x111214)

    private let size: CGSize
    private let base: RGB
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
        base = CoverPalette.slates[random.index(CoverPalette.slates.count)]
        stepCount = Self.stepCount(side: side, random: &random)
        tilt = random.value(in: -12...12)
        turn = random.value(in: 2...6) * (random.bool() ? 1 : -1)
        // A wide cover lets the core wander further sideways than a square one.
        let sideways = size.width > size.height * 1.2 ? 0.22 : 0.14
        focus = CGPoint(
            x: size.width * (0.5 + random.value(in: -sideways...sideways)),
            y: size.height * (0.5 + random.value(in: -0.12...0.12))
        )
        coreSide = side * random.value(in: Self.coreShare(side: side))
    }

    /// The core's side as a share of the cover's: larger on small covers, where a small core
    /// would shrink to a speck.
    private static func coreShare(side: CGFloat) -> ClosedRange<Double> {
        if side < tinySide {
            return 0.26...0.32
        }
        if side < smallSide {
            return 0.16...0.21
        }
        return 0.11...0.17
    }

    private static func stepCount(side: CGFloat, random: inout SeededRandom) -> Int {
        if side < tinySide {
            return 2
        }
        if side < smallSide {
            return 3 + random.index(2)
        }
        return 5 + random.index(3)
    }

    func draw(in context: inout GraphicsContext) {
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(base.color))
        let outerSide = max(size.width, size.height) * Self.outerOvershoot
        let innerSide = coreSide * 1.9
        for step in 0..<stepCount {
            let progress = stepCount == 1 ? 1 : Double(step) / Double(stepCount - 1)
            // Steps shrink geometrically, as the mark's do: equal looking gaps toward the core.
            let side = outerSide * pow(innerSide / outerSide, progress)
            let fill = base.mixed(with: Self.deep, by: Self.innerDarkening * progress)
            drawStep(
                in: &context,
                side: side,
                center: center(at: progress),
                rotation: .degrees(tilt + turn * Double(step)),
                fill: fill,
                progress: progress
            )
        }
        drawCore(in: &context)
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
        fill: RGB,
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
        let shading = Gradient(colors: [
            fill.mixed(with: RGB(0xFFFFFF), by: Self.topLight).color,
            fill.color,
        ])
        step.fill(
            shape,
            with: .linearGradient(
                shading,
                startPoint: CGPoint(x: 0, y: rect.minY),
                endPoint: CGPoint(x: 0, y: rect.maxY)
            )
        )
        // The rims warm toward the core, like the copper light on the mark's inner edges.
        let width = max(0.5, side * 0.005)
        step.stroke(shape, with: .color(.white.opacity(0.06 * (1 - progress))), lineWidth: width)
        let warmth = 0.5 * progress * progress
        let warm = CoverPalette.copper.color.opacity(warmth)
        step.stroke(shape, with: .color(warm), lineWidth: width)
    }

    private func drawCore(in context: inout GraphicsContext) {
        var core = context
        core.translateBy(x: focus.x, y: focus.y)
        core.rotate(by: .degrees(tilt + turn * Double(stepCount)))
        let rect = CGRect(x: -coreSide / 2, y: -coreSide / 2, width: coreSide, height: coreSide)
        let shape = Path(
            roundedRect: rect,
            cornerRadius: coreSide * Self.cornerShare,
            style: .continuous
        )
        core.fill(shape, with: .color(CoverPalette.copper.color))
    }
}

/// The mark's colours: a few close slates, one of them a touch warm, and one copper.
enum CoverPalette {
    static let slates = [RGB(0x2C2E34), RGB(0x26282D), RGB(0x323338), RGB(0x232529), RGB(0x2F2C2B)]
    static let copper = RGB(0xE07A3F)
}

/// A colour as three channels, so covers can mix their own shades.
struct RGB {
    let red: Double
    let green: Double
    let blue: Double

    init(_ hex: UInt32) {
        red = Double((hex >> 16) & 0xFF) / 255
        green = Double((hex >> 8) & 0xFF) / 255
        blue = Double(hex & 0xFF) / 255
    }

    private init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    var color: Color {
        Color(red: red, green: green, blue: blue)
    }

    func mixed(with other: RGB, by share: Double) -> RGB {
        RGB(
            red: red + (other.red - red) * share,
            green: green + (other.green - green) * share,
            blue: blue + (other.blue - blue) * share
        )
    }
}

/// The same numbers for the same seed on every launch and device. Swift's `hashValue` changes
/// per process, so the seed goes through FNV-1a, then SplitMix64.
struct SeededRandom {
    private var state: UInt64

    init(seed: String) {
        var hash: UInt64 = 0xCBF2_9CE4_8422_2325
        for byte in seed.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01B3
        }
        state = hash
    }

    mutating func next() -> UInt64 {
        state = state &+ 0x9E37_79B9_7F4A_7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        return mixed ^ (mixed >> 31)
    }

    /// A number in `0..<1`.
    mutating func unit() -> Double {
        Double(next() >> 11) / Double(UInt64(1) << 53)
    }

    mutating func value(in range: ClosedRange<Double>) -> Double {
        range.lowerBound + (range.upperBound - range.lowerBound) * unit()
    }

    mutating func index(_ count: Int) -> Int {
        Int(next() % UInt64(count))
    }

    mutating func bool() -> Bool {
        next() & 1 == 0
    }
}

#Preview("Covers") {
    let seeds = [
        "https://example.com/slow-software",
        "https://video.example.org/garden-cities",
        "https://code.example.net/tidy-tabs",
        "https://example.com/sourdough",
        "https://app.example.org/plain-calendar",
        "https://example.com/another",
    ]
    VStack(spacing: 16) {
        AbstractCover(seed: seeds[0])
            .aspectRatio(1.6, contentMode: .fit)
            .clipShape(.rect(cornerRadius: 28, style: .continuous))
        HStack {
            ForEach(seeds, id: \.self) { seed in
                AbstractCover(seed: seed)
                    .frame(width: 52, height: 52)
                    .clipShape(.rect(cornerRadius: 12, style: .continuous))
            }
        }
    }
    .padding()
}
