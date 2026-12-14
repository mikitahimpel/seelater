import StashAPI
import StashUI
import SwiftUI

/// More like this: links from the person's own Stash that share this one's tags (or title), as a
/// row of cards that slides to the screen's edges. A card zooms open into its link's screen.
/// Nothing shows until there is something to show.
struct MoreLikeThis: View {
    /// A card's width: two and a bit fit across, so the row reads as one to scroll.
    private static let cardWidth: CGFloat = 156
    private static let coverHeight: CGFloat = 116
    private static let coverRadius: CGFloat = 18

    let link: StashAPI.Link
    let model: LinksModel
    /// The page's text margin, so the first card lines up with the text above it.
    let margin: CGFloat

    @Environment(\.coverZoom) private var coverZoom
    @State private var related: [StashAPI.Link] = []
    @State private var arrivedAt = Date.distantPast

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !related.isEmpty {
                Text("More like this")
                    .stashText(.sectionHeader)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, margin)
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        ForEach(Array(related.enumerated()), id: \.element.id) { order, link in
                            card(link)
                                .wellDropIn(order: order)
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, margin, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollIndicators(.hidden)
                .wellArrivals(at: arrivedAt)
            }
        }
        .animation(.spring(duration: 0.35, bounce: 0), value: related.map(\.id))
        .task(id: link.id) {
            let found = await model.related(to: link)
            arrivedAt = Date()
            related = found
        }
    }

    private func card(_ link: StashAPI.Link) -> some View {
        NavigationLink(value: LinkRoute(id: link.id)) {
            VStack(alignment: .leading, spacing: 8) {
                let shape = RoundedRectangle(cornerRadius: Self.coverRadius, style: .continuous)
                LinkCover(seed: LinkDisplay.host(link.url), image: LinkDisplay.imageURL(link))
                    .frame(width: Self.cardWidth, height: Self.coverHeight)
                    .clipShape(shape)
                    .coverRim(shape)
                    .zoomSource(id: link.id, in: coverZoom)
                Text(StashTypography.title(LinkDisplay.title(link)))
                    .stashText(.compactTitle, tone: .primary)
                    .lineLimit(2, reservesSpace: true)
                Text(LinkDisplay.host(link.url))
                    .stashText(.meta, tone: .secondary)
                    .lineLimit(1)
            }
            .frame(width: Self.cardWidth, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.coverPress)
        .accessibilityIdentifier("related-\(link.id.rawValue)")
    }
}
