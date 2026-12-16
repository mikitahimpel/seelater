import SeeLaterUI
import SwiftUI

struct SignInButtonStyle: ButtonStyle {
    enum Surface {
        case light
        case glass
    }

    private static let minHeight: CGFloat = 52
    private static let verticalPadding: CGFloat = 12
    private static let horizontalPadding: CGFloat = 20
    private static let pressedScale: CGFloat = 0.97
    private static let lightFill = Color(red: 0.925, green: 0.918, blue: 0.906)
    private static let lightText = Color(white: 0.1)

    let surface: Surface

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .seeLaterText(.action)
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
