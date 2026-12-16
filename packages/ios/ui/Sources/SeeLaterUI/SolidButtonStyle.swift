import SwiftUI

public struct SolidButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(.background)
            .frame(maxWidth: .infinity, minHeight: ActionBarMetrics.height)
            .background(.primary, in: .capsule)
            .opacity(isEnabled ? 1 : 0.5)
            .scaleEffect(configuration.isPressed ? ActionBarMetrics.pressedScale : 1)
            .animation(.spring(duration: 0.25, bounce: 0), value: configuration.isPressed)
            .contentShape(.capsule)
    }
}

public extension ButtonStyle where Self == SolidButtonStyle {
    static var solid: SolidButtonStyle { SolidButtonStyle() }
}
