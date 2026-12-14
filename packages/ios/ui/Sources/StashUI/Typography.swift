import SwiftUI

/// The app's type styles, each a font with its tracking and leading, so text is set the same way
/// on every screen. Screens use these instead of setting fonts themselves. Every style follows
/// Dynamic Type.
public enum StashTextStyle: Sendable {
    /// A screen's one big promise, such as the sign-in headline: SF bold at large-title size,
    /// tracked tight and set close, as display type is.
    case display
    /// The sentence or two under a display line: body size, regular, with room between lines.
    case lead
    /// A button's label.
    case action
    /// A quiet line under the actions, such as a link for people without an account.
    case fine

    /// Large type looks loose at the tracking it is drawn with, so display lines close up.
    private static let displayTracking: CGFloat = -0.6
    /// Display lines sit about 1.1× their size apart: as close as the descenders of one line
    /// and the capitals of the next allow.
    private static let displayLineHeight: CGFloat = 1.1
    /// Lead text gets about 1.35× its size between lines, so two short lines read as one
    /// paragraph rather than a list.
    private static let leadLineHeight: CGFloat = 1.35

    var font: Font {
        switch self {
        case .display: .system(.largeTitle, weight: .bold)
        case .lead: .body
        case .action: .body.weight(.semibold)
        case .fine: .footnote
        }
    }

    var tracking: CGFloat {
        switch self {
        case .display: Self.displayTracking
        case .lead, .action, .fine: 0
        }
    }

    /// The line height as a multiple of the font's size; `nil` keeps the font's own.
    var lineHeight: AttributedString.LineHeight? {
        switch self {
        case .display: .multiple(factor: Self.displayLineHeight)
        case .lead: .multiple(factor: Self.leadLineHeight)
        case .action, .fine: nil
        }
    }
}

public extension View {
    /// Sets the text inside in one of the app's type styles.
    func stashText(_ style: StashTextStyle) -> some View {
        self
            .font(style.font)
            .tracking(style.tracking)
            .lineHeight(style.lineHeight)
    }
}
