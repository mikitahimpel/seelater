import SeeLaterAPI
import SeeLaterUI
import SwiftUI

struct TodayRow: View {
    private static var coverSide: CGFloat { 76 }

    let pick: TodayPick
    let isNewSinceYesterday: Bool
    var zoom: Namespace.ID?

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 14))
        layout {
            RemoteThumbnail(
                url: OwnerAvatar.url(forPage: pick.url) ?? pick.imageURL.flatMap(URL.init(string:)),
                fallbackURL: pick.imageURL.flatMap(URL.init(string:)),
                seed: pick.site,
                side: Self.coverSide,
                pageURL: pick.url
            )
            .zoomSource(pick.id, in: zoom, cornerRadius: ZoomSourceRadius.thumbnail)
            text
            Spacer(minLength: 0)
        }
        .contentShape(.rect)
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
