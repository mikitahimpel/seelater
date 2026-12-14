import StashAPI
import StashUI
import SwiftUI

/// What a row of the Inbox or of search shows: the picture, the title (after a small copper dot
/// while the link is new), the summary, and a line with the site and when it was saved.
struct LinkRow: View {
    /// The side of the thumbnail, in points.
    private static var thumbnailSide: CGFloat { 56 }
    /// The side of the dot that marks a new link, in points.
    private static var newDotSide: CGFloat { 7 }

    let link: StashAPI.Link

    @Environment(\.coverZoom) private var coverZoom

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            RemoteThumbnail(
                url: LinkDisplay.imageURL(link),
                seed: LinkDisplay.host(link.url),
                side: Self.thumbnailSide
            )
            .zoomSource(id: link.id, in: coverZoom)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    if link.status == .new {
                        newDot
                    }
                    Text(LinkDisplay.title(link))
                        .font(.headline)
                        .foregroundStyle(titleStyle)
                        .lineLimit(2)
                }
                if let summary = link.summary, !summary.isEmpty {
                    Text(summary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                meta
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    /// A done link reads quieter, as it does in the web app's Done feed.
    private var titleStyle: HierarchicalShapeStyle {
        link.status == .done ? .secondary : .primary
    }

    /// Unread, in the mark's copper, centred on the title's first line.
    private var newDot: some View {
        Circle()
            .fill(Color.copper)
            .frame(width: Self.newDotSide, height: Self.newDotSide)
            // Its middle sits half an x-height above the title's baseline.
            .alignmentGuide(.firstTextBaseline) { dimensions in
                dimensions[.bottom] + 1.5
            }
            .accessibilityLabel("New")
    }

    private var meta: some View {
        HStack(spacing: 6) {
            Text(LinkDisplay.host(link.url))
                .lineLimit(1)
            Text("·")
                .accessibilityHidden(true)
            Text(link.createdAt, format: .relative(presentation: .named))
                .lineLimit(1)
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }
}
