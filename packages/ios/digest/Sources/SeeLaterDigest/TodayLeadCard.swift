import SeeLaterUI
import SwiftUI

struct TodayLeadCard: View {
    let pick: TodayPick
    let isNewSinceYesterday: Bool
    var zoom: Namespace.ID?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            RemotePicture(
                url: pick.imageURL.flatMap(URL.init(string:)), seed: pick.site, frame: .hero,
                omitsWeakPicture: true
            )
            .frame(maxWidth: .infinity)
            .zoomSource(pick.id, in: zoom, cornerRadius: ZoomSourceRadius.hero)
            VStack(alignment: .leading, spacing: 6) {
                TodayMeta(pick: pick, isNewSinceYesterday: isNewSinceYesterday)
                Text(pick.title)
                    .textStyle(.cardTitle)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                if let summary = pick.summary {
                    WholeWordsText(summary, lines: 3, style: .body, tone: .secondary)
                }
            }
            .frame(maxWidth: ReadingMeasure.maxWidth, alignment: .leading)
            .padding(.horizontal, 4)
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
