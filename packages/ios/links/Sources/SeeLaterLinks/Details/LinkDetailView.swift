import SeeLaterAPI
import SeeLaterPlatform
import SeeLaterUI
import SwiftUI

struct LinkDetailView: View {
    private static var textMargin: CGFloat { 24 }
    private static var titleHandoff: CGFloat { 36 }
    private static var faviconSide: CGFloat { 18 }
    private static var actionBarHeight: CGFloat { 64 }
    private static var barSpacing: CGFloat { 24 }

    let id: LinkID
    let model: LinksModel
    var fallback: SeeLaterAPI.Link?

    @Environment(\.openLink) private var openLink
    @Environment(\.dismiss) private var dismiss
    @State private var isEditing = false
    @State private var confirmsDelete = false
    @State private var scroll: CGFloat = 0
    @State private var hasOpened = false
    @State private var openTaps = 0
    @State private var shareTaps = 0

    var body: some View {
        Group {
            if let link = model.link(id) ?? fallback {
                content(link)
            } else {
                ContentUnavailableView(
                    "Link deleted",
                    systemImage: "trash",
                    description: Text("This link is no longer in SeeLater.")
                )
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayModeInline()
        .onAppear { hasOpened = true }
        .sensoryFeedback(.impact(weight: .light), trigger: hasOpened)
        .sensoryFeedback(.impact(weight: .light), trigger: openTaps)
        .sensoryFeedback(.impact(weight: .light), trigger: shareTaps)
        .task(id: id) {
            if let link = model.link(id) ?? fallback {
                await model.openDetails(link)
            }
        }
    }

    private func content(_ link: SeeLaterAPI.Link) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                CoverHeader(link: link, scroll: scroll)
                article(link)
                    .padding(.horizontal, Self.textMargin)
                    .padding(.top, 22)
                MoreLikeThis(link: link, model: model, margin: Self.textMargin)
                    .padding(.top, 36)
            }
            .padding(.bottom, Self.barSpacing)
        }
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top
        } action: { _, offset in
            scroll = offset
        }
        .accessibilityIdentifier("link-detail")
        .coverUnderBar(showsTopEdge: true)
        .safeAreaBar(edge: .bottom, spacing: 0) {
            actionBar(link)
        }
        .linkNotices(model, clearance: Self.actionBarHeight)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(LinkDisplay.title(link))
                    .font(.headline)
                    .lineLimit(1)
                    .opacity(barTitleOpacity)
                    .accessibilityHidden(barTitleOpacity < 1)
            }
            ToolbarItem(placement: .primaryAction) {
                moreMenu(link)
            }
        }
        .sheet(isPresented: $isEditing) {
            LinkEditView(link: link, model: model)
        }
        .confirmationDialog(
            "Delete this link?",
            isPresented: $confirmsDelete,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                dismiss()
                Task { await model.delete(link) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You can undo it for a moment.")
        }
    }

    // MARK: The page

    private var barTitleOpacity: Double {
        let gone = CoverHeader.height + 40
        return min(max((scroll - gone) / Self.titleHandoff, 0), 1)
    }

    private func article(_ link: SeeLaterAPI.Link) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            site(link)
            Text(SeeLaterTypography.title(LinkDisplay.title(link)))
                .seeLaterText(.detailTitle, tone: .primary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 8)
            savedLine(link)
                .padding(.top, 10)
            summary(link)
                .padding(.top, 20)
            if !link.tags.isEmpty {
                TagCapsules(tags: link.tags)
                    .padding(.top, 24)
            }
        }
        .readingMeasure()
        .textSelection(.enabled)
    }

    private func site(_ link: SeeLaterAPI.Link) -> some View {
        HStack(spacing: 8) {
            RemoteThumbnail(
                url: LinkDisplay.faviconURL(link),
                seed: LinkDisplay.host(link.url),
                side: Self.faviconSide
            )
            Text(siteName(link))
                .seeLaterText(.compactTitle, tone: .secondary)
                .lineLimit(1)
        }
    }

    private func savedLine(_ link: SeeLaterAPI.Link) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                savedLineParts(link, separated: true)
            }
            VStack(alignment: .leading, spacing: 4) {
                savedLineParts(link, separated: false)
            }
        }
        .seeLaterText(.meta, tone: .secondary)
    }

    @ViewBuilder private func savedLineParts(_ link: SeeLaterAPI.Link, separated: Bool) -> some View {
        if let space = link.space {
            SpaceLabel(name: space.name, color: space.color)
                .fixedSize(horizontal: separated, vertical: false)
            if separated {
                Text(MetaLine.separator)
                    .accessibilityHidden(true)
            }
        }
        Text(saved(link))
            .fixedSize(horizontal: separated, vertical: false)
    }

    @ViewBuilder private func summary(_ link: SeeLaterAPI.Link) -> some View {
        if let summary = link.summary, !summary.isEmpty {
            Text(summary)
                .seeLaterText(.reading, tone: .primary)
                .fixedSize(horizontal: false, vertical: true)
        } else if link.enrichedAt == nil {
            Text("The summary is on its way.")
                .seeLaterText(.reading, tone: .secondary)
        }
    }

    // MARK: Actions

    private func actionBar(_ link: SeeLaterAPI.Link) -> some View {
        floatingButtons(link)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func floatingButtons(_ link: SeeLaterAPI.Link) -> some View {
        FloatingGlassBar {
            Button {
                open(link)
            } label: {
                Label("Open", systemImage: "safari")
            }
            .buttonStyle(.solid)
            .accessibilityIdentifier("detail-open")
            DetailDoneButton(link: link, model: model)
            if let url = LinkDisplay.url(link) {
                ShareLink(item: url) {
                    Label("Share", systemImage: "square.and.arrow.up")
                        .labelStyle(.iconOnly)
                }
                .buttonStyle(.glassCapsule)
                .simultaneousGesture(TapGesture().onEnded { shareTaps += 1 })
            }
        }
    }

    private func moreMenu(_ link: SeeLaterAPI.Link) -> some View {
        Menu {
            Button {
                isEditing = true
            } label: {
                Label("Edit Title and Tags", systemImage: "pencil")
            }
            .accessibilityIdentifier("detail-edit")
            Section {
                ForEach(model.commandTargets, id: \.id) { device in
                    OpenOnDeviceButton(link: link, device: device, model: model)
                }
                if let url = LinkDisplay.url(link) {
                    Button {
                        Clipboard.copy(url)
                        model.copied()
                    } label: {
                        Label("Copy Link", systemImage: "doc.on.doc")
                    }
                }
            }
            Section {
                Button(role: .destructive) {
                    confirmsDelete = true
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        } label: {
            Label("More", systemImage: "ellipsis")
        }
        .accessibilityIdentifier("detail-more")
    }

    // MARK: Text

    private func siteName(_ link: SeeLaterAPI.Link) -> String {
        let host = LinkDisplay.host(link.url)
        guard let author = link.author, !author.isEmpty else {
            return host
        }
        return MetaLine.text([host, author])
    }

    private func saved(_ link: SeeLaterAPI.Link) -> String {
        let when = link.createdAt.formatted(.relative(presentation: .named))
        guard let device = model.device(link.sourceDeviceId) else {
            return "Saved \(when)"
        }
        return "Saved \(when) from \(device.name)"
    }

    private func open(_ link: SeeLaterAPI.Link) {
        guard let url = LinkDisplay.url(link) else {
            return
        }
        openTaps += 1
        openLink(url)
        Task { await model.markOpened(link) }
    }
}

private struct DetailDoneButton: View {
    let link: SeeLaterAPI.Link
    let model: LinksModel

    var body: some View {
        let isDone = link.status == .done
        Button {
            Task { await model.toggleDone(link) }
        } label: {
            Label(isDone ? "Back to Inbox" : "Done", systemImage: "checkmark")
                .labelStyle(.iconOnly)
                .symbolEffect(.bounce, value: isDone)
        }
        .buttonStyle(.glassCapsule(isOn: isDone))
        .accessibilityValue(isDone ? "Done" : "In Inbox")
        .accessibilityRemoveTraits(isDone ? [] : .isSelected)
        .accessibilityIdentifier("detail-done")
    }
}

private struct TagCapsules: View {
    let tags: [TagName]

    var body: some View {
        WrappingStack(spacing: 8) {
            ForEach(tags, id: \.self) { tag in
                Text(tag)
                    .seeLaterText(.meta, tone: .secondary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(.fill.tertiary, in: .capsule)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Tags: \(tags.joined(separator: ", "))")
    }
}

private struct WrappingStack: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(width: proposal.width ?? .infinity, subviews: subviews)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        var y = bounds.minY
        for row in rows(width: bounds.width, subviews: subviews) {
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

    private func rows(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var current = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let gap = current.indices.isEmpty ? 0 : spacing
            if current.width + gap + size.width > width, !current.indices.isEmpty {
                rows.append(current)
                current = Row()
            }
            current.width += (current.indices.isEmpty ? 0 : spacing) + size.width
            current.height = max(current.height, size.height)
            current.indices.append(index)
        }
        if !current.indices.isEmpty {
            rows.append(current)
        }
        return rows
    }
}

extension View {
    @ViewBuilder func coverUnderBar(showsTopEdge: Bool) -> some View {
        #if os(iOS)
        toolbarBackgroundVisibility(.hidden, for: .navigationBar)
            .scrollEdgeEffectStyle(.soft, for: [.top, .bottom])
            .scrollEdgeEffectHidden(!showsTopEdge, for: .top)
        #else
        self
        #endif
    }

    @ViewBuilder func navigationBarTitleDisplayModeInline() -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }
}

#Preview("Link") {
    let model = LinksModel(service: SampleLinksService(), devices: SampleDevicesService())
    NavigationStack {
        LinkDetailView(id: LinkID("link-1"), model: model)
    }
    .task { await model.reload() }
    .linkBrowser()
}
