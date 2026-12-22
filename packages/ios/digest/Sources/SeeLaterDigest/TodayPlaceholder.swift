import SeeLaterAPI
import SwiftUI

struct TodayPlaceholder: View {
    private static let rowCount = 4
    private static let sideMargin: CGFloat = 20

    private static let picks: [TodayPick] = (0...rowCount).map { index in
        TodayPick(
            id: LinkID("placeholder-\(index)"),
            url: "https://site\(index).example/page",
            title: "A saved page with a title long enough to fill two lines",
            summary: "A short summary of what the page says, long enough for a few lines of text.",
            site: "site\(index).example",
            type: nil,
            isNew: false,
            imageURL: nil,
            savedAt: Date(timeIntervalSince1970: 1_750_000_000)
        )
    }

    var body: some View {
        ForEach(Array(Self.picks.enumerated()), id: \.element.id) { index, pick in
            Group {
                if index == 0 {
                    TodayLeadCard(pick: pick, isNewSinceYesterday: false)
                } else {
                    TodayRow(pick: pick, isNewSinceYesterday: false)
                }
            }
            .redacted(reason: .placeholder)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .listRowInsets(insets(isLead: index == 0))
            .listRowSeparator(.hidden)
        }
    }

    private func insets(isLead: Bool) -> EdgeInsets {
        let vertical: (top: CGFloat, bottom: CGFloat) = isLead ? (8, 20) : (10, 10)
        return EdgeInsets(
            top: vertical.top,
            leading: Self.sideMargin,
            bottom: vertical.bottom,
            trailing: Self.sideMargin
        )
    }
}
