import SeeLaterAPI
import SeeLaterUI
import SwiftUI

struct LinkCard: View {
    static let width: CGFloat = 156
    static let coverHeight: CGFloat = 116

    let link: SeeLaterAPI.Link
    let identifier: String

    var body: some View {
        NavigationLink(value: LinkRoute(id: link.id)) {
            VStack(alignment: .leading, spacing: 8) {
                LinkCover(
                    seed: LinkDisplay.host(link.url), image: LinkDisplay.imageURL(link),
                    pageURL: link.url,
                    frame: .card, isVideo: LinkDisplay.isVideo(link)
                )
                    .frame(width: Self.width, height: Self.coverHeight, alignment: .bottom)
                Text(SeeLaterTypography.title(LinkDisplay.title(link)))
                    .seeLaterText(.compactTitle, tone: .primary)
                    .lineLimit(2, reservesSpace: true)
                Text(LinkDisplay.host(link.url))
                    .seeLaterText(.meta, tone: .secondary)
                    .lineLimit(1)
            }
            .frame(width: Self.width, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.coverPress)
        .accessibilityIdentifier(identifier)
    }
}
