import SwiftUI

public struct GlassCapsuleButtonStyle: ButtonStyle {
    private static let minWidth: CGFloat = 64

    let isOn: Bool

    public init(isOn: Bool = false) {
        self.isOn = isOn
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(isOn ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .frame(minWidth: Self.minWidth, minHeight: ActionBarMetrics.height)
            .contentShape(.capsule)
            .glassEffect(glass, in: .capsule)
            .scaleEffect(configuration.isPressed ? ActionBarMetrics.pressedScale : 1)
            .animation(.spring(duration: 0.25, bounce: 0), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.2), value: isOn)
    }

    private var glass: Glass {
        isOn ? .regular.tint(.copper).interactive() : .regular.interactive()
    }
}

public extension ButtonStyle where Self == GlassCapsuleButtonStyle {
    static var glassCapsule: GlassCapsuleButtonStyle { GlassCapsuleButtonStyle() }

    static func glassCapsule(isOn: Bool) -> GlassCapsuleButtonStyle {
        GlassCapsuleButtonStyle(isOn: isOn)
    }
}

enum ActionBarMetrics {
    static let height: CGFloat = 52
    static let pressedScale: CGFloat = 0.97
}
