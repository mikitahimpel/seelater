import SeeLaterAPI
import SeeLaterUI
import SwiftUI

struct MoreLikeThis: View {
    let link: SeeLaterAPI.Link
    let model: LinksModel
    let margin: CGFloat

    @State private var related: [SeeLaterAPI.Link] = []
    @State private var arrivedAt = Date.distantPast

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !related.isEmpty {
                Text("More like this")
                    .seeLaterText(.sectionHeader)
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
        .task(id: "\(link.id.rawValue) \(link.tags)") {
            let found = await model.related(to: link)
            arrivedAt = Date()
            related = found
        }
    }
}
