import CoreGraphics
#if canImport(UIKit)
import UIKit
#endif
import StashPlatform
import StashUI
import SwiftUI

extension EnvironmentValues {
    /// Where site icons come from: the sites themselves, cached. Tests and previews replace it.
    @Entry var siteIcons: SiteIconLoader = .shared
}

/// A site's own icon, aspect-fit on a small rounded tile. The well (`LinkCover`) shows until the
/// icon arrives and stays when the site has none.
struct SiteIconTile: View {
    /// The corner radius as a share of the side, close to an app icon's.
    private static var cornerShare: CGFloat { 0.22 }
    /// The space around the icon inside its tile, as a share of the side.
    private static var insetShare: CGFloat { 0.12 }

    let pageURL: String
    let reportedIcon: String?
    let side: CGFloat

    @Environment(\.siteIcons) private var loader
    @State private var icon: CGImage?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: side * Self.cornerShare, style: .continuous)
        ZStack {
            LinkCover(seed: SiteName.registrableDomain(of: pageURL))
            if let icon {
                Color.white
                Image(decorative: icon, scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .padding(side * Self.insetShare)
                    .transition(.opacity)
            }
        }
        .frame(width: side, height: side)
        .clipShape(shape)
        .overlay { shape.strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.5) }
        .animation(.easeOut(duration: 0.2), value: icon != nil)
        .task(id: pageURL) {
            icon = await loader.icon(forPage: pageURL, reportedIcon: reportedIcon)
        }
        .accessibilityHidden(true)
    }
}

/// The icons of a group's sites in a fanned stack, the biggest site on top.
struct SiteIconStack: View {
    /// How many icons the stack shows.
    private static var limit: Int { 3 }
    private static var side: CGFloat { 34 }
    /// How much of each icon the next one covers.
    private static var overlap: CGFloat { 10 }
    /// The ring in the card's colour that separates one icon from the next.
    private static var ringWidth: CGFloat { 2.5 }

    let rows: [TabRow]

    var body: some View {
        let shown = Array(rows.prefix(Self.limit))
        HStack(spacing: -Self.overlap) {
            ForEach(Array(shown.enumerated()), id: \.element.id) { index, row in
                SiteIconTile(
                    pageURL: row.tab.url,
                    reportedIcon: row.tab.faviconUrl,
                    side: Self.side
                )
                .padding(Self.ringWidth)
                .background(Color.cardBackground, in: .rect(cornerRadius: Self.side * 0.3))
                .zIndex(Double(shown.count - index))
            }
        }
    }
}

extension Color {
    /// The colour of a grouped list's row, to cut an icon out of the one behind it.
    static var cardBackground: Color {
        #if canImport(UIKit)
        Color(uiColor: .secondarySystemGroupedBackground)
        #else
        Color(white: 0.5)
        #endif
    }
}
