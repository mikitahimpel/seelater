import SeeLaterAPI
import SeeLaterUI
import SwiftUI

enum LinkPlaceholder {
    private static let title = "A saved page with a title long enough to fill two lines"
    private static let summary = "A short summary of what the page says, long enough for two lines."

    static func links(_ count: Int) -> [SeeLaterAPI.Link] {
        (0..<count).map { index in
            SeeLaterAPI.Link(
                id: LinkID("placeholder-\(index)"),
                url: "https://site\(index).example/page",
                title: title,
                status: .seen,
                summary: summary,
                tags: [],
                createdAt: Date(timeIntervalSince1970: 1_750_000_000)
            )
        }
    }
}

struct LinkRowsPlaceholder: View {
    static let rowCount = 8

    var body: some View {
        ForEach(LinkPlaceholder.links(Self.rowCount), id: \.id) { link in
            LinkRow(link: link)
                .loadingPlaceholder()
        }
    }
}

struct LinkCardsPlaceholder: View {
    private static let cardCount = 4

    let margin: CGFloat

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: 14) {
                ForEach(LinkPlaceholder.links(Self.cardCount), id: \.id) { link in
                    LinkCard(link: link, identifier: "placeholder-\(link.id.rawValue)")
                }
            }
        }
        .contentMargins(.horizontal, margin, for: .scrollContent)
        .scrollIndicators(.hidden)
        .scrollDisabled(true)
        .loadingPlaceholder()
    }
}
