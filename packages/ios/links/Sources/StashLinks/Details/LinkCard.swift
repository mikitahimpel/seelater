import StashAPI
import StashUI
import SwiftUI

struct LinkCard: View {
    static let width: CGFloat = 156
    private static let coverHeight: CGFloat = 116

    let link: StashAPI.Link
    let identifier: String

    @Environment(\.coverZoom) private var coverZoom

    var body: some View {
        NavigationLink(value: LinkRoute(id: link.id)) {
            VStack(alignment: .leading, spacing: 8) {
                LinkCover(
                    seed: LinkDisplay.host(link.url), image: LinkDisplay.imageURL(link),
                    frame: .card
                )
                    .frame(width: Self.width, height: Self.coverHeight)
                    .zoomSource(id: link.id, in: coverZoom)
                Text(StashTypography.title(LinkDisplay.title(link)))
                    .stashText(.compactTitle, tone: .primary)
                    .lineLimit(2, reservesSpace: true)
                Text(LinkDisplay.host(link.url))
                    .stashText(.meta, tone: .secondary)
                    .lineLimit(1)
            }
            .frame(width: Self.width, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.coverPress)
        .accessibilityIdentifier(identifier)
    }
}
