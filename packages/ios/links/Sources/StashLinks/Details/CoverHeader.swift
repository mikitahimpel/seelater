import StashAPI
import StashUI
import SwiftUI

/// The top of a link's screen: the cover from edge to edge, under the glass bar buttons. It
/// stretches when the page is pulled down, its steps turn as the page scrolls, and on opening
/// they unwind outward as the screen grows out of the row.
struct CoverHeader: View {
    /// The header's height at rest.
    static let height: CGFloat = 380
    /// The rounding where the cover meets the page.
    private static let bottomRadius: CGFloat = 32
    /// Degrees the steps turn per point of scroll.
    private static let turnPerPoint: Double = 0.12
    /// How far wound the steps start when the screen opens.
    private static let openingWind: Double = -42

    let link: StashAPI.Link
    /// Points the page has scrolled: negative while it is pulled down.
    let scroll: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var unwind: Double = 0

    var body: some View {
        let stretch = max(0, -scroll)
        let shape = UnevenRoundedRectangle(
            bottomLeadingRadius: Self.bottomRadius,
            bottomTrailingRadius: Self.bottomRadius,
            style: .continuous
        )
        RemotePicture(url: LinkDisplay.imageURL(link), seed: LinkDisplay.host(link.url))
            .coverTurn(reduceMotion ? 0 : unwind + scroll * Self.turnPerPoint)
            .frame(height: Self.height + stretch)
            .clipShape(shape)
            .coverRim(shape)
            // Pinned to the top of the screen while pulled, so it stretches instead of moving.
            .offset(y: -stretch)
            .frame(height: Self.height, alignment: .bottom)
            .onAppear(perform: openWell)
            .accessibilityHidden(true)
    }

    private func openWell() {
        guard !reduceMotion else {
            return
        }
        unwind = Self.openingWind
        withAnimation(.spring(duration: 0.7, bounce: 0)) {
            unwind = 0
        }
    }
}
