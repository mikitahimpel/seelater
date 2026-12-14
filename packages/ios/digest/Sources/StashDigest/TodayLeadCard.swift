import StashUI
import SwiftUI

/// The first pick: a large cover on top, then the line with the site, the title and the summary.
struct TodayLeadCard: View {
    /// The cover's height, in points: a wide picture that leads the screen.
    private static var coverHeight: CGFloat { 190 }
    private static var coverRadius: CGFloat { 22 }

    let pick: TodayPick
    let isNewSinceYesterday: Bool
    /// Where a link's screen zooms out of: this card's cover.
    var zoom: Namespace.ID?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // StashUI's picture with its seeded cover, framed as a card here: `RemoteThumbnail`
            // is square, and a lead wants a wide picture.
            RemotePicture(url: pick.imageURL.flatMap(URL.init(string:)), seed: pick.site)
                .frame(maxWidth: .infinity)
                .frame(height: Self.coverHeight)
                .clipShape(.rect(cornerRadius: Self.coverRadius, style: .continuous))
                .zoomSource(pick.id, in: zoom)
            VStack(alignment: .leading, spacing: 6) {
                TodayMeta(pick: pick, isNewSinceYesterday: isNewSinceYesterday)
                Text(pick.title)
                    .font(.title2.weight(.bold))
                    .lineLimit(3)
                if let summary = pick.summary {
                    Text(summary)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }
            }
            .padding(.horizontal, 4)
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
