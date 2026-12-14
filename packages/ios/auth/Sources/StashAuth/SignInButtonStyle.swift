import StashUI
import SwiftUI

/// The sign-in screen's two buttons, one capsule shape and height so they line up as a pair:
/// `light` is a soft off-white with dark words (Google's own sign-in button on a dark field),
/// `glass` is Liquid Glass with white words.
struct SignInButtonStyle: ButtonStyle {
    enum Surface {
        case light
        case glass
    }

    /// The height of a large system button.
    private static let minHeight: CGFloat = 52
    /// Room above and below the words once they grow past one line at large text sizes.
    private static let verticalPadding: CGFloat = 12
    private static let horizontalPadding: CGFloat = 20
    /// How far the button shrinks while pressed.
    private static let pressedScale: CGFloat = 0.97
    /// A warm light grey rather than white, so the capsule sits on the dark field without glaring.
    private static let lightFill = Color(red: 0.925, green: 0.918, blue: 0.906)
    private static let lightText = Color(white: 0.1)

    let surface: Surface

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .stashText(.action)
            .multilineTextAlignment(.center)
            .padding(.vertical, Self.verticalPadding)
            .padding(.horizontal, Self.horizontalPadding)
            .frame(maxWidth: .infinity, minHeight: Self.minHeight)
            .modifier(SurfaceModifier(surface: surface))
            .contentShape(.capsule)
            .opacity(isEnabled ? 1 : 0.6)
            .scaleEffect(configuration.isPressed ? Self.pressedScale : 1)
            .animation(.spring(duration: 0.25, bounce: 0), value: configuration.isPressed)
    }

    private struct SurfaceModifier: ViewModifier {
        let surface: Surface

        func body(content: Content) -> some View {
            switch surface {
            case .light:
                content
                    .foregroundStyle(SignInButtonStyle.lightText)
                    .background(SignInButtonStyle.lightFill, in: .capsule)
            case .glass:
                content
                    .foregroundStyle(.white)
                    .glassEffect(.regular.interactive(), in: .capsule)
            }
        }
    }
}
