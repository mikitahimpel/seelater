import SwiftUI

/// The page colour laid over content that passes under an edge of the screen: darkest at the
/// very edge (dark mode darkens, light mode lightens), eased to nothing, so no band or line
/// shows. The blur comes from the system's scroll edge effect on the same edge; this adds the
/// tint that keeps text over it readable. With Reduce Transparency the tint is solid.
public struct ProgressiveEdgeScrim: View {
    /// How many stops the eased fade has: enough that no step shows.
    private static let stopCount = 16
    /// How strongly the page colour covers the content at the edge. Below 1, so the content
    /// stays a little visible there, as in Photos.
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

    /// Opaque (times `peak`) at the screen's edge, clear at the far side, along a smoothstep
    /// curve so the fade has no visible start.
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
    /// Lays `ProgressiveEdgeScrim` over this view's top edge, down to `reach` points below the
    /// top safe area, running under the status bar.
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
