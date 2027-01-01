import SwiftUI

/// A site's name led by its icon. A site without an icon shows the name alone, never a stand-in.
/// While the icon is being looked up its place is kept, so the name does not move when it arrives.
public struct SiteIconLabel<Label: View>: View {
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
        if case .icon(let known) = SiteIconCache.shared.lookup(forPage: pageURL) {
            _lookup = State(initialValue: IconLookup(page: pageURL, icon: known))
        } else if case .none = SiteIconCache.shared.lookup(forPage: pageURL) {
            _lookup = State(initialValue: IconLookup(page: pageURL, icon: nil))
        }
    }

    public var body: some View {
        HStack(spacing: spacing) {
            if let icon {
                SiteIconImage(icon: icon, side: iconSide)
                    .transition(.opacity)
            } else if !isLookedUp {
                Color.clear
                    .frame(width: iconSide, height: iconSide)
            }
            label
        }
        .animation(reduceMotion ? nil : SkeletonMetrics.fade, value: icon == nil)
        .task(id: pageURL) {
            guard !isLookedUp else {
                return
            }
            let found = await SiteIconCache.shared.icon(forPage: pageURL, from: source)
            lookup = IconLookup(page: pageURL, icon: found)
        }
    }

    private var isLookedUp: Bool {
        lookup?.page == pageURL
    }

    private var icon: SiteIcon? {
        isLookedUp ? lookup?.icon : nil
    }
}
