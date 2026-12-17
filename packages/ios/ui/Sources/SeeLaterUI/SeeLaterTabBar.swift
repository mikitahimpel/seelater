import SwiftUI

public struct SeeLaterTabBarItem<ID: Hashable & Sendable>: Identifiable, Sendable {
    public let id: ID
    public let title: String
    public let systemImage: String

    public init(id: ID, title: String, systemImage: String) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
    }
}

public struct SeeLaterTabBar<ID: Hashable & Sendable>: View {
    private static var maxTypeSize: DynamicTypeSize { .xLarge }
    private static var highlightOpacity: Double { 0.3 }

    let items: [SeeLaterTabBarItem<ID>]
    @Binding var selection: ID
    let addLabel: String
    let add: () -> Void

    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Namespace private var glass
    @State private var bottomSafeInset: CGFloat = 0
    @State private var addTaps = 0

    public init(
        items: [SeeLaterTabBarItem<ID>],
        selection: Binding<ID>,
        addLabel: String,
        add: @escaping () -> Void
    ) {
        self.items = items
        self._selection = selection
        self.addLabel = addLabel
        self.add = add
    }

    private var metrics: TabBarMetrics {
        TabBarMetrics(
            isCompactHeight: verticalSizeClass == .compact,
            bottomSafeInset: bottomSafeInset
        )
    }

    public var body: some View {
        GlassEffectContainer(spacing: TabBarMetrics.capsuleToCircle) {
            HStack(spacing: TabBarMetrics.capsuleToCircle) {
                tabs
                addButton
            }
        }
        .dynamicTypeSize(...Self.maxTypeSize)
        .padding(.horizontal, metrics.sideMargin)
        .padding(.bottom, metrics.bottomPadding)
        .background(insetReader)
        .sensoryFeedback(.selection, trigger: selection)
        .sensoryFeedback(.impact(weight: .light), trigger: addTaps)
    }

    private var insetReader: some View {
        GeometryReader { proxy in
            Color.clear
                .onChange(of: proxy.safeAreaInsets.bottom, initial: true) { _, inset in
                    bottomSafeInset = inset
                }
        }
    }

    private var tabs: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                tab(item)
            }
        }
        .padding(TabBarMetrics.highlightInset)
        .frame(height: metrics.height)
        .glassEffect(.regular, in: .capsule)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
    }

    private func tab(_ item: SeeLaterTabBarItem<ID>) -> some View {
        let isSelected = item.id == selection
        return Button {
            guard !isSelected else {
                return
            }
            withAnimation(.smooth(duration: 0.3)) {
                selection = item.id
            }
        } label: {
            tabLabel(item)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    if isSelected {
                        Capsule()
                            .fill(.primary.opacity(Self.highlightOpacity))
                            .matchedGeometryEffect(id: "highlight", in: glass)
                    }
                }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .accessibilityLabel(item.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("tab-\(item.title.lowercased().replacing(" ", with: "-"))")
    }

    @ViewBuilder
    private func tabLabel(_ item: SeeLaterTabBarItem<ID>) -> some View {
        if metrics.isCompactHeight {
            HStack(spacing: 6) {
                tabIcon(item)
                tabTitle(item)
            }
        } else {
            VStack(spacing: 3) {
                tabIcon(item)
                tabTitle(item)
            }
        }
    }

    private func tabIcon(_ item: SeeLaterTabBarItem<ID>) -> some View {
        Image(systemName: item.systemImage)
            .font(.title3)
            .imageScale(.medium)
            .symbolVariant(.fill)
            .frame(height: 24)
    }

    private func tabTitle(_ item: SeeLaterTabBarItem<ID>) -> some View {
        Text(item.title)
            .font(.caption2.weight(.medium))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    private var addButton: some View {
        Button {
            addTaps += 1
            add()
        } label: {
            Image(systemName: "plus")
                .font(.title2.weight(.regular))
                .frame(width: metrics.height, height: metrics.height)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .glassEffect(.regular.interactive(), in: .circle)
        .accessibilityLabel(addLabel)
        .accessibilityIdentifier("add-link")
    }
}
