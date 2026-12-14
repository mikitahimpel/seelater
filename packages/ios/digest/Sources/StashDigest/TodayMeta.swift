import SwiftUI

/// "example.com · 4 min", led by a grey "New" when the link came in since yesterday. Links
/// that are merely unopened carry no mark: when most of them are, a mark on each is noise.
struct TodayMeta: View {
    let pick: TodayPick
    var isNewSinceYesterday = false
    var font: Font = .footnote

    var body: some View {
        HStack(spacing: 5) {
            if isNewSinceYesterday {
                Text("New")
                    .fontWeight(.semibold)
                separator
            }
            Text(pick.site)
                .lineLimit(1)
            separator
            Text("\(pick.minutes) min")
                .lineLimit(1)
                .accessibilityLabel("about \(pick.minutes) minutes")
        }
        .font(font)
        .foregroundStyle(.secondary)
    }

    private var separator: some View {
        Text("·")
            .accessibilityHidden(true)
    }
}
