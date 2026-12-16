import SwiftUI

public struct ProgressiveEdgeScrim: View {
    private static let stopCount = 16
    private static let edgeTint: Double = 0.6

    let edge: VerticalEdge

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public init(edge: VerticalEdge) {
        self.edge = edge
    }

    public var body: some View {
        Rectangle()
            .fill(.background)
            .mask(fade(peak: reduceTransparency ? 1 : Self.edgeTint))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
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
