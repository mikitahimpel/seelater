import SwiftUI

public enum LoadingPlaceholderText {
    public static let reservedSubtitle = "\u{00A0}"
}

public enum SkeletonMetrics {
    public static let period: TimeInterval = 1.6
    public static let dimmedOpacity: Double = 0.5
    public static let fadeDuration: TimeInterval = 0.25
    static let barHeightRatio: CGFloat = 0.62
    static let tileRadiusRatio: CGFloat = 0.22

    public static var fill: Color {
        #if canImport(UIKit)
        Color(uiColor: .tertiarySystemFill)
        #else
        Color.gray.opacity(0.12)
        #endif
    }

    public static var fade: Animation {
        .easeOut(duration: fadeDuration)
    }

    static func opacity(at date: Date) -> Double {
        let phase = date.timeIntervalSinceReferenceDate / period
        let wave = 0.5 - 0.5 * cos(phase * 2 * .pi)
        return 1 - (1 - dimmedOpacity) * wave
    }
}

public enum SkeletonWidths {
    private static let titles: [CGFloat] = [0.82, 0.64, 0.9, 0.72, 0.58, 0.86]
    private static let seconds: [CGFloat] = [0.56, 0.4, 0.62, 0.34, 0.5, 0.44]
    private static let metas: [CGFloat] = [0.42, 0.34, 0.48, 0.38, 0.3, 0.45]
    private static let summaries: [CGFloat] = [0.94, 0.78, 0.88, 0.7, 0.84, 0.92]

    public static func title(_ index: Int) -> CGFloat { titles[index % titles.count] }
    public static func second(_ index: Int) -> CGFloat { seconds[index % seconds.count] }
    public static func meta(_ index: Int) -> CGFloat { metas[index % metas.count] }
    public static func summary(_ index: Int) -> CGFloat { summaries[index % summaries.count] }
}

public struct SkeletonLine: View {
    private let style: SeeLaterTextStyle
    private let width: CGFloat
    private let alignment: Alignment

    public init(_ style: SeeLaterTextStyle, width: CGFloat, alignment: Alignment = .leading) {
        self.style = style
        self.width = width
        self.alignment = alignment
    }

    public var body: some View {
        Text("\u{00A0}")
            .seeLaterText(style)
            .frame(maxWidth: .infinity, alignment: .leading)
            .hidden()
            .overlay {
                GeometryReader { proxy in
                    Capsule()
                        .fill(SkeletonMetrics.fill)
                        .frame(
                            width: proxy.size.width * width,
                            height: proxy.size.height * SkeletonMetrics.barHeightRatio
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
                }
            }
    }
}

public struct SkeletonTile: View {
    private let radius: CGFloat?

    public init(radius: CGFloat? = nil) {
        self.radius = radius
    }

    public var body: some View {
        if let radius {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(SkeletonMetrics.fill)
        } else {
            GeometryReader { proxy in
                RoundedRectangle(
                    cornerRadius: min(proxy.size.width, proxy.size.height)
                        * SkeletonMetrics.tileRadiusRatio,
                    style: .continuous
                )
                .fill(SkeletonMetrics.fill)
            }
        }
    }
}

public struct SkeletonCover: View {
    private let frame: CoverFrame

    public init(_ frame: CoverFrame) {
        self.frame = frame
    }

    public var body: some View {
        CoverShape(frame).fill(SkeletonMetrics.fill)
    }
}

struct SkeletonBreathing: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            content.opacity(reduceMotion ? 1 : SkeletonMetrics.opacity(at: timeline.date))
        }
    }
}

struct SkeletonHandoff<Value: Equatable>: ViewModifier {
    let value: Value

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : SkeletonMetrics.fade, value: value)
    }
}

public extension View {
    func skeletonHandoff(value: some Equatable) -> some View {
        modifier(SkeletonHandoff(value: value))
    }

    func skeleton() -> some View {
        modifier(SkeletonBreathing())
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Loading")
    }
}
