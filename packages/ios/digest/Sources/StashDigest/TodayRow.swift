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

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            RemoteThumbnail(
                url: pick.imageURL.flatMap(URL.init(string:)),
                seed: pick.site,
                side: Self.coverSide
            )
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

/// Pressing a card or a row gives under the finger at once and springs back on release.
struct TodayPressStyle: ButtonStyle {
    /// Subtle, as a press should be: the card stays where it is.
    private static var pressedScale: CGFloat { 0.98 }
    private static var pressedOpacity: Double { 0.85 }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? Self.pressedScale : 1)
            .opacity(configuration.isPressed ? Self.pressedOpacity : 1)
            .animation(.spring(duration: 0.25, bounce: 0), value: configuration.isPressed)
    }
}
