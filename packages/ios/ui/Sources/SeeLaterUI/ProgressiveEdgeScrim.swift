import SwiftUI

public struct ProgressiveEdgeScrim: View {
    private static let stopCount = 16
    private static let edgeTint: Double = 0.6
    private static let veilTint: Double = 0.7

    let edge: VerticalEdge
    let solidFraction: Double

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public init(edge: VerticalEdge, solidFraction: Double = 0) {
        self.edge = edge
        self.solidFraction = solidFraction
    }

    public var body: some View {
        Group {
            if solidFraction > 0 {
                veil
            } else {
                Rectangle()
                    .fill(.background)
                    .mask(fade(peak: reduceTransparency ? 1 : Self.edgeTint))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var veil: some View {
        ZStack {
            if !reduceTransparency {
                Rectangle().fill(.regularMaterial)
            }
            Rectangle().fill(.background.opacity(reduceTransparency ? 1 : Self.veilTint))
        }
        .mask(veilFade)
    }

    private var veilFade: LinearGradient {
        let tail = (1...Self.stopCount).map { step -> Gradient.Stop in
            let progress = Double(step) / Double(Self.stopCount)
            let eased = 1 - progress * progress * (3 - 2 * progress)
            let location = solidFraction + (1 - solidFraction) * progress
            return Gradient.Stop(color: .black.opacity(eased), location: location)
        }
        let stops = [
            Gradient.Stop(color: .black, location: 0),
            Gradient.Stop(color: .black, location: solidFraction),
        ] + tail
        return LinearGradient(
            stops: stops,
            startPoint: edge == .top ? .top : .bottom,
            endPoint: edge == .top ? .bottom : .top
        )
    }

    private func fade(peak: Double) -> LinearGradient {
        let stops = (0...Self.stopCount).map { step -> Gradient.Stop in
            let location = Double(step) / Double(Self.stopCount)
            let eased = 1 - location * location * (3 - 2 * location)
            return Gradient.Stop(color: .black.opacity(peak * eased), location: location)
        }
        return LinearGradient(
            stops: stops,
            startPoint: edge == .top ? .top : .bottom,
            endPoint: edge == .top ? .bottom : .top
        )
    }
}

extension View {
    public func topEdgeScrim(reach: CGFloat) -> some View {
        overlay(alignment: .top) {
            GeometryReader { proxy in
                ProgressiveEdgeScrim(edge: .top)
                    .frame(height: proxy.safeAreaInsets.top + reach)
                    .ignoresSafeArea(edges: .top)
            }
            .allowsHitTesting(false)
        }
    }
}
