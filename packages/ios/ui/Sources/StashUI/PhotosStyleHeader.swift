import SwiftUI

extension View {
    /// A root screen's header as in Photos: a large bold title at the top left with a quiet line
    /// under it, Liquid Glass buttons on the title's row at the right, and the content running
    /// edge to edge under all of it, blurred and darkened towards the top (see
    /// `ProgressiveEdgeScrim`). The title stays large however far the content scrolls. The
    /// navigation bar is hidden; pushed screens still get theirs.
    ///
    /// `accessory` sits under the title row, inside the header (Search's field), so it stays put
    /// as the content scrolls under it.
    public func photosStyleHeader<Trailing: View, Accessory: View>(
        title: String,
        subtitle: String? = nil,
        @ViewBuilder trailing: () -> Trailing = { EmptyView() },
        @ViewBuilder accessory: () -> Accessory
    ) -> some View {
        modifier(
            PhotosStyleHeader(
                title: title,
                subtitle: subtitle,
                trailing: trailing(),
                accessory: accessory()
            )
        )
    }

    public func photosStyleHeader<Trailing: View>(
        title: String,
        subtitle: String? = nil,
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) -> some View {
        photosStyleHeader(title: title, subtitle: subtitle, trailing: trailing) { EmptyView() }
    }
}

private struct PhotosStyleHeader<Trailing: View, Accessory: View>: ViewModifier {
    /// How far below the header's text the fade runs on, so the content comes clear gradually.
    private static var fadeBelow: CGFloat { 36 }
    /// The scrim at the bottom, over the floating tab bar and a little above it.
    private static var bottomReach: CGFloat { 150 }

    let title: String
    let subtitle: String?
    let trailing: Trailing
    let accessory: Accessory

    @Environment(\.headerBanner) private var banner
    @State private var headerHeight: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .navigationTitle(title)
            #if os(iOS)
            .toolbarVisibility(.hidden, for: .navigationBar)
            #endif
            // The system's edge effect does the blur; the scrim adds the page colour on top.
            .scrollEdgeEffectStyle(.soft, for: [.top, .bottom])
            .overlay(alignment: .top) {
                // Before the inset below, so this reads the status bar's height alone.
                GeometryReader { proxy in
                    ProgressiveEdgeScrim(edge: .top)
                        .frame(height: proxy.safeAreaInsets.top + headerHeight + Self.fadeBelow)
                        .ignoresSafeArea(edges: .top)
                }
                .allowsHitTesting(false)
            }
            .safeAreaBar(edge: .top, spacing: 0) {
                header
                    .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) {
                        headerHeight = $0
                    }
            }
            .overlay(alignment: .bottom) {
                ProgressiveEdgeScrim(edge: .bottom)
                    .frame(height: Self.bottomReach)
                    .ignoresSafeArea(edges: .bottom)
                    .allowsHitTesting(false)
            }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            titleRow
            if let banner {
                banner
            }
            accessory
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 12)
    }

    private var titleRow: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.largeTitle.bold())
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            GlassEffectContainer(spacing: 12) {
                HStack(spacing: 12) {
                    trailing
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.headerGlass)
            }
        }
    }
}

/// A header button: its icon alone, in a Liquid Glass circle of one fixed size, as the glass
/// buttons of Photos. A tall symbol (a person) and a flat one (a filter) give the same circle,
/// and no control size's padding decides it. `.iconOnly` keeps the title for VoiceOver.
public struct HeaderGlassButtonStyle: ButtonStyle {
    /// The circle's diameter, the same as the system's own glass bar buttons.
    public static var side: CGFloat { 44 }
    /// The icon's point size inside it.
    private static var iconSize: CGFloat { 20 }
    private static var pressedScale: CGFloat { 0.94 }

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(.iconOnly)
            .font(.system(size: Self.iconSize, weight: .regular))
            .foregroundStyle(.primary)
            .frame(width: Self.side, height: Self.side)
            .contentShape(.circle)
            .glassEffect(.regular.interactive(), in: .circle)
            .scaleEffect(configuration.isPressed ? Self.pressedScale : 1)
            .animation(.spring(duration: 0.25, bounce: 0), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == HeaderGlassButtonStyle {
    public static var headerGlass: HeaderGlassButtonStyle { HeaderGlassButtonStyle() }
}

extension EnvironmentValues {
    /// A card the screen's header shows under its title, pushing the content down: the copied
    /// link and the Ask Claude card. The app sets it on the screens that offer one.
    @Entry public var headerBanner: AnyView?
}
