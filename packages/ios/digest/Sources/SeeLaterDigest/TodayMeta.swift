import SeeLaterUI
import SwiftUI

struct TodayMeta: View {
    let pick: TodayPick
    var isNewSinceYesterday = false
    var style = SeeLaterTextStyle.meta

    var body: some View {
        Text(MetaLine.text(parts))
            .textStyle(style)
            .foregroundStyle(.secondary)
            .lineLimit(1)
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
