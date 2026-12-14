import SwiftUI

/// A secondary button beside `.solid` in a floating bar: Liquid Glass in the same capsule and
/// height, so the row reads as one set. `isOn` fills it with copper, for a state that is set
/// (a link that is done).
public struct GlassCapsuleButtonStyle: ButtonStyle {
    /// Wide enough that an icon-only button is a capsule, not a circle squeezed by its label.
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

/// The sizes the buttons of a floating action bar share.
enum ActionBarMetrics {
    /// The height of a large system button.
    static let height: CGFloat = 52
    /// How far a button shrinks while pressed.
    static let pressedScale: CGFloat = 0.97
}
