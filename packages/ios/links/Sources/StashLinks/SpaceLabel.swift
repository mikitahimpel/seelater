import StashAPI
import SwiftUI

/// A space's name with a small dot in its browser colour, as the browser shows its tab group.
struct SpaceLabel: View {
    /// The side of the colour dot, in points.
    private static var dotSide: CGFloat { 8 }

    let name: String
    let color: SpaceColor?

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(Self.tint(color))
                .frame(width: Self.dotSide, height: Self.dotSide)
                .accessibilityHidden(true)
            Text(name)
        }
    }

    /// The browser's colour of a tab group; a space without one gets a quiet grey.
    static func tint(_ color: SpaceColor?) -> Color {
        switch color {
        case .blue:
            .blue
        case .red:
            .red
        case .yellow:
            .yellow
        case .green:
            .green
        case .pink:
            .pink
        case .purple:
            .purple
        case .cyan:
            .cyan
        case .orange:
            .orange
        case .grey, nil:
            .gray
        }
    }
}
