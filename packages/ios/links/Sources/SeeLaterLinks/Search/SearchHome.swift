import SeeLaterAPI
import SeeLaterPlatform
import SeeLaterUI
import SwiftUI

struct SearchHome: View {
    static let margin: CGFloat = 20

    let model: LinksModel
    let search: (String) -> Void

    @State private var arrivedAt = Date.distantPast

    var body: some View {
        let suggestions = model.searchSuggestions
        Group {
            if suggestions.isEmpty {
                emptyOrLoading
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        recent
                        topics(suggestions.tags)
                        recentlySaved(suggestions.recentlySaved)
                        rediscover(suggestions.rediscover)
                    }
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
            }
        }
        .skeletonHandoff(value: suggestions.isEmpty)
        .task {
            if !model.hasReloaded {
                await model.reload()
            }
            arrivedAt = Date()
        }
        .accessibilityIdentifier("search-home")
    }

    @ViewBuilder private var emptyOrLoading: some View {
        if model.feed.isLoaded {
            EmptyWell(
                title: "Nothing to find yet",
                detail: "Save a page from any app and search finds it by what it says."
            )
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                skeletonSection(headerWidth: 0.42) {
                    ChipFlow(spacing: 8) {
                        ForEach(Self.chipWidths, id: \.self) { width in
                            Capsule()
                                .fill(SkeletonMetrics.fill)
                                .frame(width: width, height: Self.chipHeight)
                        }
                    }
                    .padding(.horizontal, Self.margin)
                    .skeleton()
                }
                skeletonSection(headerWidth: 0.5) {
                    LinkCardsPlaceholder(margin: Self.margin)
                }
            }
            .padding(.top, 8)
        }
        .scrollDisabled(true)
    }

    private static let chipHeight: CGFloat = 34
    private static let chipWidths: [CGFloat] = [78, 104, 92, 84, 110]

    private func skeletonSection<Content: View>(
        headerWidth: CGFloat,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SkeletonLine(.sectionHeader, width: headerWidth)
                .padding(.horizontal, Self.margin)
                .skeleton()
            content()
        }
    }

    @ViewBuilder private var recent: some View {
        let terms = model.recentSearches.terms
        if !terms.isEmpty {
            section("Recent searches") {
                Button("Clear") { model.clearRecentSearches() }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
                    .accessibilityIdentifier("clear-recent-searches")
            } content: {
                ChipFlow(spacing: 8) {
                    ForEach(terms, id: \.self) { term in
                        SearchChip(title: term) { search(term) }
                    }
                }
                .padding(.horizontal, Self.margin)
            }
        }
    }

    @ViewBuilder private func topics(_ tags: [String]) -> some View {
        if !tags.isEmpty {
            section("Browse by topic") {
                ChipFlow(spacing: 8) {
                    ForEach(tags, id: \.self) { tag in
                        SearchChip(title: tag) { search(tag) }
                    }
                }
                .padding(.horizontal, Self.margin)
            }
        }
    }

    @ViewBuilder private func recentlySaved(_ links: [SeeLaterAPI.Link]) -> some View {
        if !links.isEmpty {
            section("Recently saved") {
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        ForEach(Array(links.enumerated()), id: \.element.id) { order, link in
                            LinkCard(link: link, identifier: "recent-\(link.id.rawValue)")
                                .wellDropIn(order: order)
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, Self.margin, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollIndicators(.hidden)
                .wellArrivals(at: arrivedAt)
            }
        }
    }

    @ViewBuilder private func rediscover(_ links: [SeeLaterAPI.Link]) -> some View {
        if !links.isEmpty {
            section("Rediscover") {
                VStack(spacing: 20) {
                    ForEach(links, id: \.id) { link in
                        RediscoverCard(link: link)
                    }
                }
                .padding(.horizontal, Self.margin)
            }
        }
    }

    private func section<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        section(title, accessory: { EmptyView() }, content: content)
    }

    private func section<Accessory: View, Content: View>(
        _ title: String,
        @ViewBuilder accessory: () -> Accessory,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title)
                    .seeLaterText(.sectionHeader)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 12)
                accessory()
            }
            .padding(.horizontal, Self.margin)
            content()
        }
    }
}

struct RediscoverCard: View {
    private static let coverHeight: CGFloat = 168

    let link: SeeLaterAPI.Link

    /// A video that names a picture takes its height from its own 16:9 frame.
    private var coverHeight: CGFloat? {
        let aspect = CoverFrame.card.aspect(
            namesPicture: LinkDisplay.imageURL(link) != nil, isVideo: LinkDisplay.isVideo(link)
        )
        return aspect == nil ? Self.coverHeight : nil
    }

    var body: some View {
        NavigationLink(value: LinkRoute(id: link.id)) {
            VStack(alignment: .leading, spacing: 10) {
                LinkCover(
                    seed: LinkDisplay.host(link.url), image: LinkDisplay.imageURL(link),
                    pageURL: link.url,
                    frame: .card, isVideo: LinkDisplay.isVideo(link)
                )
                    .frame(maxWidth: .infinity)
                    .frame(height: coverHeight)
                VStack(alignment: .leading, spacing: 4) {
                    Text(savedAgo)
                        .seeLaterText(.meta, tone: .secondary)
                    Text(SeeLaterTypography.title(LinkDisplay.title(link)))
                        .seeLaterText(.rowTitle, tone: .primary)
                        .lineLimit(2)
                    Text(LinkDisplay.host(link.url))
                        .seeLaterText(.meta, tone: .secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.coverPress)
        .accessibilityIdentifier("rediscover-\(link.id.rawValue)")
    }

    private var savedAgo: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return "From " + formatter.localizedString(for: link.createdAt, relativeTo: AppClock.now)
    }
}

struct SearchChip: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .controlSize(.regular)
        .tint(.primary)
        .accessibilityIdentifier("chip-\(title)")
    }
}

struct ChipFlow: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = layoutRows(in: proposal.width ?? .infinity, subviews: subviews)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(
        in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) {
        var y = bounds.minY
        for row in layoutRows(in: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func layoutRows(in available: CGFloat, subviews: Subviews) -> [Row] {
        var rows = [Row()]
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let needed = rows[rows.count - 1].indices.isEmpty ? size.width : size.width + spacing
            if rows[rows.count - 1].width + needed > available, !rows[rows.count - 1].indices.isEmpty {
                rows.append(Row())
            }
            let isFirst = rows[rows.count - 1].indices.isEmpty
            rows[rows.count - 1].width += isFirst ? size.width : size.width + spacing
            rows[rows.count - 1].height = max(rows[rows.count - 1].height, size.height)
            rows[rows.count - 1].indices.append(index)
        }
        return rows
    }
}
