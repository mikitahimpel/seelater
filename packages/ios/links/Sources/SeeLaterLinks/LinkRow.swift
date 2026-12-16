import SeeLaterAPI
import SeeLaterUI
import SwiftUI

struct LinkRow: View {
    private static var thumbnailSide: CGFloat { 56 }
    private static var newDotSide: CGFloat { 6 }
    private static let dotAlignment = Alignment(horizontal: .leading, vertical: .firstTextBaseline)
    private static var textGap: CGFloat { 12 }

    let link: SeeLaterAPI.Link

    @Environment(\.coverZoom) private var coverZoom
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Self.textGap))
        layout {
            RemoteThumbnail(
                url: LinkDisplay.thumbnailURL(link),
                fallbackURL: LinkDisplay.imageURL(link),
                seed: LinkDisplay.host(link.url),
                side: Self.thumbnailSide,
                pageURL: link.url
            )
            text
            if !typeSize.isAccessibilitySize {
                Spacer(minLength: 0)
            }
        }
        .padding(.vertical, 4)
        .contentShape(.rect)
        .zoomSource(id: link.id, in: coverZoom)
        .accessibilityElement(children: .combine)
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(SeeLaterTypography.title(LinkDisplay.title(link)))
                .seeLaterText(.rowTitle, tone: titleTone)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                .fixedSize(horizontal: false, vertical: true)
                .overlay(alignment: Self.dotAlignment) {
                    if link.status == .new {
                        newDot
                    }
                }
            if let summary = link.summary, !summary.isEmpty {
                WholeWordsText(summary, lines: summaryLines, style: .summary, tone: .secondary)
            }
            meta
        }
    }

    private var summaryLines: Int {
        typeSize.isAccessibilitySize ? 4 : 2
    }

    private var titleTone: SeeLaterTextTone {
        link.status == .done ? .secondary : .primary
    }

    private var newDot: some View {
        Circle()
            .fill(Color.copper)
            .frame(width: Self.newDotSide, height: Self.newDotSide)
            .alignmentGuide(.firstTextBaseline) { dimensions in
                dimensions[.bottom] + 2.5
            }
            .offset(x: -(Self.textGap + Self.newDotSide) / 2)
            .accessibilityLabel("New")
    }

    private var meta: some View {
        let when = link.createdAt.formatted(.relative(presentation: .named))
        return Text(MetaLine.text([LinkDisplay.host(link.url), when]))
            .seeLaterText(.meta, tone: .secondary)
            .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
    }
}
