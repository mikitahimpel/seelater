import SwiftUI

/// A site's icon as the site drew it, clipped to the icon radius, never on a white plate. Only a
/// dark mark on a clear ground gets a plate, in dark mode, in the system's neutral fill.
public struct SiteIconImage: View {
    static let cornerShare: CGFloat = 0.22
    /// Room round a mark on its plate, so the mark does not touch the plate's curve.
    private static let plateInsetShare: CGFloat = 0.14

    let icon: SiteIcon
    let side: CGFloat

    @Environment(\.colorScheme) private var colorScheme

    public init(icon: SiteIcon, side: CGFloat) {
        self.icon = icon
        self.side = side
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: side * Self.cornerShare, style: .continuous)
        ZStack {
            if hasPlate {
                shape.fill(.fill.secondary)
            }
            Image(decorative: icon.image, scale: 1)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .padding(hasPlate ? side * Self.plateInsetShare : 0)
        }
        .frame(width: side, height: side)
        .clipShape(shape)
        .overlay {
            if hasRim {
                shape.strokeBorder(.primary.opacity(0.1), lineWidth: 0.5)
            }
        }
    }

    private var hasPlate: Bool {
        icon.isDarkMarkOnClear && colorScheme == .dark
    }

    /// A shaped icon keeps its own outline; a rim would draw a square the site never drew.
    private var hasRim: Bool {
        icon.isOpaqueToTheEdge || hasPlate
    }
}
