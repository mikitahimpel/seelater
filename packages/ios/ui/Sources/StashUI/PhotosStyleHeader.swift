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
                .labelStyle(HeaderIconLabelStyle())
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                // Regular, not large: the circles stay small beside the big title, as in Photos.
                .controlSize(.regular)
            }
        }
    }
}

/// The header's buttons show their icon alone, in one square, so a tall symbol (a person) and a
/// flat one (a filter) give glass circles of the same size.
private struct HeaderIconLabelStyle: LabelStyle {
    private static var side: CGFloat { 20 }

    func makeBody(configuration: Configuration) -> some View {
        // Through `.iconOnly`, so VoiceOver still reads the title.
        Label(configuration)
            .labelStyle(.iconOnly)
            .frame(width: Self.side, height: Self.side)
    }
}
