import StashAPI
import StashUI
import SwiftUI

/// A space's name, after a small dot in the colour of its tab group in the browser. A space
/// without a colour gets no dot: a grey stand-in would look like a colour it doesn't have.
struct SpaceLabel: View {
    /// The side of the colour dot, in points.
    private static var dotSide: CGFloat { 7 }

    let name: String
    let color: SpaceColor?

    var body: some View {
        HStack(spacing: 5) {
            if let color {
                Circle()
                    .fill(Self.tone(color))
                    .frame(width: Self.dotSide, height: Self.dotSide)
                    .accessibilityHidden(true)
            }
            Text(name)
        }
    }

    /// The tab group's colour, softened into the app's calm palette for light and dark. The app
    /// draws no blue anywhere, so the cool colours become slate, sage and plum: still told
    /// apart, never read as a link or a system tint.
    static func tone(_ color: SpaceColor) -> Color {
        switch color {
        case .blue:
            Self.rgb(0x7D8592)
        case .cyan:
            Self.rgb(0x7FA39A)
        case .purple:
            Self.rgb(0x9C7E96)
        case .red:
            Self.rgb(0xC0574F)
        case .yellow:
            Self.rgb(0xC9A23C)
        case .green:
            Self.rgb(0x6E9A6E)
        case .pink:
            Self.rgb(0xC27387)
        case .orange:
            .copper
        case .grey:
            Self.rgb(0x8E8E93)
        }
    }

    private static func rgb(_ hex: UInt32) -> Color {
        Color(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
