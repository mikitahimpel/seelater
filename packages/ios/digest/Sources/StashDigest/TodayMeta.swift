import StashUI
import SwiftUI

/// "New · example.com · 4 min": the app's one meta line, in the meta style and the secondary
/// colour. "New" leads only for a link saved since yesterday; links that are merely unopened carry
/// no mark, which would be noise when most of them are.
struct TodayMeta: View {
    let pick: TodayPick
    var isNewSinceYesterday = false
    var style = StashTextStyle.meta

    var body: some View {
        Text(MetaLine.text(parts))
            .textStyle(style)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            // A narrow place (the small widget) shrinks the line a little before it cuts it.
            .minimumScaleFactor(0.85)
            .truncationMode(.middle)
            .accessibilityLabel(accessibilityText)
    }

    private var parts: [String] {
        [isNewSinceYesterday ? "New" : "", pick.site, "\(pick.minutes) min"]
    }

    private var accessibilityText: String {
        let new = isNewSinceYesterday ? "New, " : ""
        return "\(new)\(pick.site), about \(pick.minutes) minutes"
    }
}
