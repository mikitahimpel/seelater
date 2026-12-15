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
