import SwiftUI

/// The colours of the mark (`packages/web/ui/src/logo/stash-mark.svg`), for the few places that
/// show the brand itself, such as the sign-in screen. Everywhere else the app stays monochrome,
/// and `copper` is its only accent.
public enum BrandPalette {
    /// The rims of the mark's steps (`#ff9a55`): the accent for a link or a mark on a dark field.
    public static let copper = Color(red: 1, green: 0.604, blue: 0.333)
    /// The lit lower edge of a rim (`#ffc08a`).
    public static let copperLit = Color(red: 1, green: 0.753, blue: 0.541)
    /// The light that rises from the core (`#ff7a2e`).
    public static let glow = Color(red: 1, green: 0.478, blue: 0.180)
    /// The dark slate field around the mark, top (`#14161a`) and bottom (`#08090b`).
    public static let fieldTop = Color(red: 0.078, green: 0.086, blue: 0.102)
    public static let fieldBottom = Color(red: 0.031, green: 0.035, blue: 0.043)
}
