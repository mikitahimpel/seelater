import StashAPI
import StashUI
import SwiftUI

/// A link picked for today, after the lead: its cover at the side, the title, a short summary,
/// and the line with the site and the reading time.
struct TodayRow: View {
    /// The side of the cover, in points: tall enough to carry the row.
    private static var coverSide: CGFloat { 76 }

    let pick: TodayPick
    let isNewSinceYesterday: Bool
    /// Where a link's screen zooms out of: this row's cover.
    var zoom: Namespace.ID?

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            RemoteThumbnail(
                url: pick.imageURL.flatMap(URL.init(string:)),
                seed: pick.site,
                side: Self.coverSide
            )
            .zoomSource(pick.id, in: zoom)
            VStack(alignment: .leading, spacing: 4) {
                Text(pick.title)
                    .font(.headline)
                    .lineLimit(2)
                if let summary = pick.summary {
                    Text(summary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                TodayMeta(pick: pick, isNewSinceYesterday: isNewSinceYesterday)
                    .padding(.top, 2)
            }
            Spacer(minLength: 0)
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
