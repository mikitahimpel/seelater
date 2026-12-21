import SeeLaterAPI
import SeeLaterUI
import SwiftUI

struct SpaceLabel: View {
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
        case .grey, .unknown:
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
