import SeeLaterPlatform
import SeeLaterUI
import SwiftUI

extension EnvironmentValues {
    @Entry public var siteIcons: SiteIconLoader = .shared
}

struct SiteIconTile: View {
    private static var cornerShare: CGFloat { 0.22 }

    let pageURL: String
    let reportedIcon: String?
    let side: CGFloat

    @Environment(\.siteIcons) private var loader
    @State private var icon: SiteIcon?

    var body: some View {
        ZStack {
            if let icon {
                SiteIconImage(icon: icon, side: side)
                    .transition(.opacity)
            } else {
                LinkCover(seed: SiteName.registrableDomain(of: pageURL))
                    .clipShape(.rect(cornerRadius: side * Self.cornerShare, style: .continuous))
                    .coverRim(.rect(cornerRadius: side * Self.cornerShare, style: .continuous))
            }
        }
        .frame(width: side, height: side)
        .animation(.easeOut(duration: 0.2), value: icon != nil)
        .task(id: pageURL) {
            let image = await loader.icon(forPage: pageURL, reportedIcon: reportedIcon)
            icon = image.map(SiteIcon.init(image:))
        }
        .accessibilityHidden(true)
    }
}
