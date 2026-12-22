import SeeLaterAPI
import SeeLaterUI
import SwiftUI

struct MoreLikeThis: View {
    let link: SeeLaterAPI.Link
    let model: LinksModel
    let margin: CGFloat

    @State private var related: [SeeLaterAPI.Link]?
    @State private var arrivedAt = Date.distantPast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if related?.isEmpty != true {
                Text("More like this")
                    .seeLaterText(.sectionHeader)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, margin)
                if let related {
                    cards(related)
                } else {
                    LinkCardsPlaceholder(margin: margin)
                }
            }
        }
        .loadingTransition(reduceMotion, value: related == nil)
        .animation(.spring(duration: 0.35, bounce: 0), value: related?.map(\.id))
        .task(id: "\(link.id.rawValue) \(link.tags)") {
            if related == nil {
                related = model.cachedRelated(to: link)
            }
            let found = await model.related(to: link)
            arrivedAt = Date()
            related = found
        }
    }

    private func cards(_ related: [SeeLaterAPI.Link]) -> some View {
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
