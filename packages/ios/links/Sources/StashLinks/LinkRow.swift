import StashAPI
import StashUI
import SwiftUI

/// What a row of the Inbox or of search shows: the picture, the title (a small copper dot hangs
/// left of it while the link is new, so the text keeps one left edge), the summary cut to whole
/// words, and a meta line with the site and when it was saved. The whole row is where the
/// link's screen zooms out of.
struct LinkRow: View {
    /// The side of the thumbnail, in points.
    private static var thumbnailSide: CGFloat { 56 }
    /// The side of the dot that marks a new link, in points.
    private static var newDotSide: CGFloat { 6 }
    /// Where the new dot hangs: on the title's first line, at its leading edge.
    private static let dotAlignment = Alignment(horizontal: .leading, vertical: .firstTextBaseline)
    /// Between the cover and the text; the new dot hangs in it.
    private static var textGap: CGFloat { 12 }

    let link: StashAPI.Link

    @Environment(\.coverZoom) private var coverZoom
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // At accessibility sizes the cover goes above the text, which then has the full width.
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
            Text(StashTypography.title(LinkDisplay.title(link)))
                .stashText(.rowTitle, tone: titleTone)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                // The title takes the lines it needs first; the summary gets what is left.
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

    /// Two lines beside the cover; more under it at accessibility sizes, where two lines hold
    /// only a few words.
    private var summaryLines: Int {
        typeSize.isAccessibilitySize ? 4 : 2
    }

    /// A done link reads quieter, as it does in the web app's Done feed.
    private var titleTone: StashTextTone {
        link.status == .done ? .secondary : .primary
    }

    /// Unread, in the mark's copper, hanging in the gap left of the title's first line.
    private var newDot: some View {
        Circle()
            .fill(Color.copper)
            .frame(width: Self.newDotSide, height: Self.newDotSide)
            // Its middle sits half an x-height above the title's baseline.
            .alignmentGuide(.firstTextBaseline) { dimensions in
                dimensions[.bottom] + 2.5
            }
            // Centred in the gap between the cover and the text.
            .offset(x: -(Self.textGap + Self.newDotSide) / 2)
            .accessibilityLabel("New")
    }

    private var meta: some View {
        let when = link.createdAt.formatted(.relative(presentation: .named))
        return Text(MetaLine.text([LinkDisplay.host(link.url), when]))
            .stashText(.meta, tone: .secondary)
            .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
    }
}
