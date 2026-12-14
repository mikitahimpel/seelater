import SwiftUI

/// The sign-in screen's primary button: a white capsule with dark text, as Google's own sign-in
/// buttons are on a dark field. It has the height of a large glass button, so the two buttons
/// under each other line up.
struct LightCapsuleButtonStyle: ButtonStyle {
    /// How far the button shrinks while pressed.
    private static let pressedScale: CGFloat = 0.97
    /// The height of a large system button.
    private static let height: CGFloat = 52
    /// A warm off-white, so the capsule sits on the dark field without glaring.
    private static let fill = Color(red: 0.965, green: 0.957, blue: 0.945)

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(Color(white: 0.08))
            .frame(maxWidth: .infinity, minHeight: Self.height)
            .background(Self.fill, in: .capsule)
            .opacity(isEnabled ? 1 : 0.6)
            .scaleEffect(configuration.isPressed ? Self.pressedScale : 1)
            .animation(.spring(duration: 0.25, bounce: 0.2), value: configuration.isPressed)
            .contentShape(.capsule)
    }
}
