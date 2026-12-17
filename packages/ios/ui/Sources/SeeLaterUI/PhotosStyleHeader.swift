import SwiftUI

extension View {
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
    private static var fadeBelow: CGFloat { 4 }
    private static var scrimRamp: CGFloat { 24 }
    private static var bottomReach: CGFloat { 150 }

    let title: String
    let subtitle: String?
    let trailing: Trailing
    let accessory: Accessory

    @Environment(\.headerBanner) private var banner
    @State private var scrolledUnder: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .navigationTitle(title)
            #if os(iOS)
            .toolbarVisibility(.hidden, for: .navigationBar)
            #endif
            .scrollEdgeEffectStyle(.soft, for: .bottom)
            .scrollEdgeEffectHidden(true, for: .top)
            .overlay(alignment: .top) {
                GeometryReader { proxy in
                    let solid = proxy.safeAreaInsets.top
                    ProgressiveEdgeScrim(edge: .top, solidFraction: solid / (solid + Self.fadeBelow))
                        .frame(height: solid + Self.fadeBelow)
                        .ignoresSafeArea(edges: .top)
                        .opacity(min(1, max(0, scrolledUnder / Self.scrimRamp)))
                }
                .allowsHitTesting(false)
            }
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top
            } action: { _, offset in
                scrolledUnder = offset
            }
            .safeAreaBar(edge: .top, spacing: 0) {
                header
            }
            .overlay(alignment: .bottom) {
                ProgressiveEdgeScrim(edge: .bottom)
                    .frame(height: Self.bottomReach)
                    .ignoresSafeArea(edges: .bottom)
                    .allowsHitTesting(false)
            }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            titleRow
            if let banner {
                banner
            }
            accessory
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 8)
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
    @Entry public var searchFieldTrailing: AnyView?
    @Entry public var headerBanner: AnyView?
}
