import SwiftUI

public enum LoadingPlaceholderText {
    public static let reservedSubtitle = "\u{00A0}"
}

public extension View {
    func loadingPlaceholder(_ isOn: Bool = true) -> some View {
        redacted(reason: isOn ? .placeholder : [])
            .allowsHitTesting(!isOn)
            .accessibilityHidden(isOn)
    }

    func loadingTransition(_ reduceMotion: Bool, value: some Equatable) -> some View {
        animation(reduceMotion ? nil : .smooth(duration: 0.3), value: value)
    }
}
