import SwiftUI

extension View {
    /// Content passing under the navigation bar, the tab bar or a floating bar dissolves through
    /// the system's soft scroll edge effect: no line, no solid bar background.
    public func softScrollEdges() -> some View {
        scrollEdgeEffectStyle(.soft, for: [.top, .bottom])
    }
}
