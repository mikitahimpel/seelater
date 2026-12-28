import SwiftUI

extension View {
    public func photosStyleHeader<Trailing: View, Accessory: View>(
        title: String,
        subtitle: String? = nil,
        showsTitle: Bool = true,
        @ViewBuilder trailing: () -> Trailing = { EmptyView() },
        @ViewBuilder accessory: () -> Accessory
    ) -> some View {
        modifier(
            PhotosStyleHeader(
                title: title,
                subtitle: subtitle,
                showsTitle: showsTitle,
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
    let title: String
    let subtitle: String?
    let showsTitle: Bool
    let trailing: Trailing
    let accessory: Accessory

    @Environment(\.headerBanner) private var banner
    @Environment(\.headerLeaves) private var leaves
    /// The stack's path only empties once a pop has finished, but the root appears as the pop
    /// begins (Back, swipe or zoom dismiss) and disappears again if a swipe is cancelled. Following
    /// those moves makes the header and the system bar switch with the transition.
    @State private var isReturning = false

    private var showsSystemBar: Bool {
        leaves && !isReturning
    }

    func body(content: Content) -> some View {
        content
            .navigationTitle(title)
            #if os(iOS)
            .toolbarVisibility(showsSystemBar ? .automatic : .hidden, for: .navigationBar)
            #endif
            .scrollEdgeEffectStyle(.soft, for: .top)
            .scrollEdgeEffectStyle(.soft, for: .bottom)
            .safeAreaBar(edge: .top, spacing: 0) {
                header
                    .opacity(showsSystemBar ? 0 : 1)
            }
            .onAppear { isReturning = true }
            .onDisappear { isReturning = false }
            .onChange(of: leaves) { _, pushed in
                if pushed {
                    isReturning = false
                }
            }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            if showsTitle {
                titleRow
                if let banner {
                    banner
                }
            }
            accessory
        }
        .padding(.horizontal, HeaderMetrics.sideMargin)
        .padding(.top, 4)
        .padding(.bottom, 8)
        .background(alignment: .top) {
            darkening
        }
    }

    private static var darkeningStops: Int { 24 }
    private static var darkeningPeak: Double { 0.9 }
    private static var darkeningTail: CGFloat { 36 }

    private var darkening: some View {
        let stops = (0...Self.darkeningStops).map { step -> Gradient.Stop in
            let location = Double(step) / Double(Self.darkeningStops)
            let eased = 1 - location * location * (3 - 2 * location)
            return Gradient.Stop(color: .black.opacity(Self.darkeningPeak * eased), location: location)
        }
        return Rectangle()
            .fill(.background)
            .mask(LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom))
            .padding(.bottom, -Self.darkeningTail)
            .ignoresSafeArea(edges: .top)
            .allowsHitTesting(false)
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

public enum HeaderMetrics {
    public static var sideMargin: CGFloat { 20 }
}

public struct HeaderGlassButtonStyle: ButtonStyle {
    public static var side: CGFloat { 44 }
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
    @Entry public var headerBanner: AnyView?
    @Entry var headerLeaves = false
}

extension View {
    /// A pushed detail brings its own navigation bar. Without this the root's title and buttons
    /// stay visible under the detail's Back button for the length of the zoom. It also stops the
    /// root asking for a hidden bar while a detail is on screen: a cancelled interactive dismiss
    /// would leave the detail without its Back and ... buttons. The header takes the bar back as
    /// soon as the root starts to reappear, not when the path empties. Apply it outside the root
    /// screen (on the stack or the list that holds `photosStyleHeader`), since the header reads it
    /// from the environment.
    public func headerLeaves(whilePushed isPushed: Bool) -> some View {
        environment(\.headerLeaves, isPushed)
    }
}
