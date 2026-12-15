import StashAPI
import StashUI
import SwiftUI

/// The top of a link's screen: the cover as a rounded card under the glass bar buttons, never
/// under the status bar, in the shape most link pictures have (YouTube's 16:9, GitHub's 2:1).
/// Its steps turn as the page scrolls, and on opening they unwind outward as the screen grows
/// out of the row.
struct CoverHeader: View {
    /// The card's width over its height: between YouTube's 16:9 and GitHub's 2:1, so both show
    /// whole or nearly (see `PictureInFrame`).
    static let aspect: CGFloat = 1.85
    /// The card's height on a common phone, for the scroll points that depend on it.
    static let height: CGFloat = 200
    /// The space between the card and the screen's sides.
    static let sideMargin: CGFloat = 16
    private static let radius: CGFloat = 28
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
        let shape = RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
        RemotePicture(url: LinkDisplay.imageURL(link), seed: LinkDisplay.host(link.url))
            .coverTurn(reduceMotion ? 0 : unwind + scroll * Self.turnPerPoint)
            .aspectRatio(Self.aspect, contentMode: .fit)
            .clipShape(shape)
            .coverRim(shape)
            .padding(.horizontal, Self.sideMargin)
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
