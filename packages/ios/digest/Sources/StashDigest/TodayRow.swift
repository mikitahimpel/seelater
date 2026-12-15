import StashAPI
import StashUI
import SwiftUI

/// A link picked for today, after the lead: its cover at the side, then the title in the row
/// style and the meta line. The summary stays on the lead card and the link's screen; rows keep
/// to what a glance needs. At the accessibility text sizes the cover sits above
/// the text, so the words get the full width.
struct TodayRow: View {
    /// The side of the cover, in points: tall enough to carry the row.
    private static var coverSide: CGFloat { 76 }

    let pick: TodayPick
    let isNewSinceYesterday: Bool
    /// Where a link's screen zooms out of: this row, so its title grows into the screen's.
    var zoom: Namespace.ID?

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 14))
        layout {
            RemoteThumbnail(
                url: pick.imageURL.flatMap(URL.init(string:)),
                seed: pick.site,
                side: Self.coverSide,
                pageURL: pick.url
            )
            text
            Spacer(minLength: 0)
        }
        .contentShape(.rect)
        .zoomSource(pick.id, in: zoom)
        .accessibilityElement(children: .combine)
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(pick.title)
                .textStyle(.rowTitle)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
            TodayMeta(pick: pick, isNewSinceYesterday: isNewSinceYesterday)
                .padding(.top, 2)
        }
        .frame(maxWidth: ReadingMeasure.maxWidth, alignment: .leading)
    }
}
