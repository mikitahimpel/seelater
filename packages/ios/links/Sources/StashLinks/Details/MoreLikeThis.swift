import StashAPI
import StashUI
import SwiftUI

/// More like this: links from the person's own Stash that share this one's tags (or title), as a
/// row of cards that slides to the screen's edges. A card zooms open into its link's screen.
/// Nothing shows until there is something to show.
struct MoreLikeThis: View {
    let link: StashAPI.Link
    let model: LinksModel
    /// The page's text margin, so the first card lines up with the text above it.
    let margin: CGFloat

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
                            LinkCard(link: link, identifier: "related-\(link.id.rawValue)")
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
        // Keyed on the tags too: a link opened from Today arrives without them, and the search
        // by its title alone finds nothing; it runs again once the stored link brings them.
        .task(id: "\(link.id.rawValue) \(link.tags)") {
            let found = await model.related(to: link)
            arrivedAt = Date()
            related = found
        }
    }
}
