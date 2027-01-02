import SeeLaterPlatform
import SeeLaterUI
import SwiftUI

struct SiteFavicon: View {
    let pageURL: String
    let side: CGFloat

    @Environment(\.coverSiteIcon) private var iconSource
    @State private var icon: CGImage?

    var body: some View {
        ZStack {
            if let icon {
                Image(decorative: icon, scale: 1)
                    .resizable()
                    .scaledToFit()
                    .clipShape(.rect(cornerRadius: side * 0.22, style: .continuous))
                    .transition(.opacity)
            } else {
                Image(systemName: "link")
                    .font(.system(size: side * 0.6, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: side, height: side)
        .animation(.easeOut(duration: 0.2), value: icon == nil)
        .task(id: pageURL) {
            icon = nil
            icon = await iconSource(pageURL)
        }
    }
}

struct AddLinkPreviewCard: View {
    let link: URL
    let preview: LinkPreview?

    private static let thumbnailSide: CGFloat = 64

    private var host: String {
        LinkPreview(url: link).host
    }

    var body: some View {
        HStack(spacing: 12) {
            RemoteThumbnail(
                url: preview?.imageURL,
                seed: host,
                side: Self.thumbnailSide,
                pageURL: link.absoluteString,
                isVideo: preview?.isVideo ?? false
            )
            VStack(alignment: .leading, spacing: 3) {
                Text(preview?.title ?? host)
                    .font(.headline)
                    .lineLimit(2)
                    .contentTransition(.opacity)
                HStack(spacing: 5) {
                    SiteFavicon(pageURL: link.absoluteString, side: 14)
                    Text(host)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .animation(.smooth(duration: 0.25), value: preview)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("add-link-preview")
    }
}
