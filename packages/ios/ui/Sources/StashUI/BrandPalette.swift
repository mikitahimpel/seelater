import SwiftUI

/// The colours of the mark (`packages/web/ui/src/logo/stash-mark.svg`), for the few places that
/// show the brand itself, such as the sign-in screen. Everywhere else the app stays monochrome,
/// and `copper` is its only accent.
public enum BrandPalette {
    /// The rims of the mark's steps (`#ff9a55`): the accent for a link or a mark on a dark field.
    public static let copper = Color(red: 1, green: 0.604, blue: 0.333)
    /// The lit centre of the core (`#ffd2a8`): the only light the brand shows, and only from a
    /// core.
    public static let coreLight = Color(red: 1, green: 0.824, blue: 0.659)
    /// The dark slate field around the mark, top (`#14161a`) and bottom (`#08090b`).
    public static let fieldTop = Color(red: 0.078, green: 0.086, blue: 0.102)
    public static let fieldBottom = Color(red: 0.031, green: 0.035, blue: 0.043)
}
