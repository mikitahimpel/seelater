import SwiftUI

/// A site's name led by its icon. A site without an icon shows the name alone, never a stand-in.
public struct SiteIconLabel<Label: View>: View {
    private static var cornerShare: CGFloat { 0.22 }

    let pageURL: String
    let iconSide: CGFloat
    let spacing: CGFloat
    let label: Label

    @Environment(\.coverSiteIcon) private var source
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lookup: IconLookup?

    public init(
        pageURL: String, iconSide: CGFloat, spacing: CGFloat = 8, @ViewBuilder label: () -> Label
    ) {
        self.pageURL = pageURL
        self.iconSide = iconSide
        self.spacing = spacing
        self.label = label()
        if let known = SiteIconCache.shared.icon(forPage: pageURL) {
            _lookup = State(initialValue: IconLookup(page: pageURL, icon: known))
        }
    }

    public var body: some View {
        HStack(spacing: spacing) {
            if let icon {
                Image(decorative: icon.image, scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: iconSide, height: iconSide)
                    .clipShape(.rect(cornerRadius: iconSide * Self.cornerShare, style: .continuous))
                    .coverRim(
                        .rect(cornerRadius: iconSide * Self.cornerShare, style: .continuous)
                    )
                    .transition(.opacity)
            }
            label
        }
        .animation(reduceMotion ? nil : SkeletonMetrics.fade, value: icon == nil)
        .task(id: pageURL) {
            guard lookup?.page != pageURL else {
                return
            }
            let found = await SiteIconCache.shared.icon(forPage: pageURL, from: source)
            lookup = IconLookup(page: pageURL, icon: found)
        }
    }

    private var icon: SiteIcon? {
        lookup?.page == pageURL ? lookup?.icon : nil
    }
}
