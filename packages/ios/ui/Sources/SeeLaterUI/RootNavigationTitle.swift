import SwiftUI

extension View {
    /// The title of a tab's root screen, drawn by the system navigation bar: a large title on the
    /// row of the bar's buttons, with a subtitle under it. The bar hands its title and items over
    /// to a pushed screen within the push itself, so nothing has to be hidden or restored by hand.
    /// Content scrolling under the bar (and under a `safeAreaBar` below it) fades into the blur
    /// with the soft edge effect instead of the hard one.
    public func rootNavigationTitle(_ title: String, subtitle: String) -> some View {
        navigationTitle(title)
            .navigationSubtitle(subtitle)
            #if os(iOS)
            .toolbarTitleDisplayMode(.inlineLarge)
            #endif
            .scrollEdgeEffectStyle(.soft, for: .top)
    }
}
