import StashUI
import SwiftUI

/// The first pick: a large cover on top, then the meta line, the title in the card style and the
/// summary, all on the cover's left edge.
struct TodayLeadCard: View {
    /// The cover's height, in points: a wide picture that leads the screen.
    private static var coverHeight: CGFloat { 190 }
    private static var coverRadius: CGFloat { 22 }

    let pick: TodayPick
    let isNewSinceYesterday: Bool
    /// Where a link's screen zooms out of: this card, so its title grows into the screen's.
    var zoom: Namespace.ID?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // StashUI's picture with its seeded cover, framed as a card here: `RemoteThumbnail`
            // is square, and a lead wants a wide picture.
            RemotePicture(url: pick.imageURL.flatMap(URL.init(string:)), seed: pick.site)
                .frame(maxWidth: .infinity)
                .frame(height: Self.coverHeight)
                .clipShape(.rect(cornerRadius: Self.coverRadius, style: .continuous))
            VStack(alignment: .leading, spacing: 6) {
                TodayMeta(pick: pick, isNewSinceYesterday: isNewSinceYesterday)
                Text(pick.title)
                    .textStyle(.cardTitle)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                if let summary = pick.summary {
                    WordFitText(summary, lines: 2, style: .summary)
                        .foregroundStyle(.secondary)
                        .padding(.top, 2)
                }
            }
            .frame(maxWidth: ReadingMeasure.maxWidth, alignment: .leading)
        }
        .contentShape(.rect)
        .zoomSource(pick.id, in: zoom)
        .accessibilityElement(children: .combine)
    }
}
