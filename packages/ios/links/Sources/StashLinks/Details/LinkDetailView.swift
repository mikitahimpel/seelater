import StashAPI
import StashPlatform
import StashUI
import SwiftUI

/// A link's screen: what it is (title, site, the AI summary), where it is kept (space, tags,
/// when and from which device it was saved), and what can be done with it. Open, Done and Share
/// float at the bottom; the rest is in the list and behind Edit.
struct LinkDetailView: View {
    /// The side of the site's picture next to its name, in points.
    private static var thumbnailSide: CGFloat { 44 }
    /// Room for the floating Open bar under a notice: a large glass button and its padding.
    private static var actionBarHeight: CGFloat { 64 }

    let id: LinkID
    let model: LinksModel

    @Environment(\.openLink) private var openLink
    @Environment(\.dismiss) private var dismiss
    @State private var isEditing = false
    @State private var confirmsDelete = false

    var body: some View {
        Group {
            if let link = model.link(id) {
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
        .hidesTabBar()
        .task(id: id) {
            if let link = model.link(id) {
                await model.openDetails(link)
            }
        }
    }

    private func content(_ link: StashAPI.Link) -> some View {
        List {
            Section {
                header(link)
            }
            Section {
                details(link)
            }
            actions(link)
            Section {
                Button(role: .destructive) {
                    confirmsDelete = true
                } label: {
                    Label("Delete", systemImage: "trash")
                }
                .accessibilityIdentifier("detail-delete")
            }
        }
        .compactSections()
        .safeAreaInset(edge: .bottom, spacing: 0) {
            actionBar(link)
        }
        .linkNotices(model, clearance: Self.actionBarHeight)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Edit") {
                    isEditing = true
                }
                .accessibilityIdentifier("detail-edit")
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
        .accessibilityIdentifier("link-detail")
    }

    // MARK: Parts

    private func header(_ link: StashAPI.Link) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                RemoteThumbnail(
                    url: LinkDisplay.imageURL(link),
                    systemImage: LinkDisplay.symbol(link.type),
                    side: Self.thumbnailSide
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text(LinkDisplay.host(link.url))
                        .font(.subheadline.weight(.medium))
                    if let author = link.author {
                        Text(author)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .lineLimit(1)
            }
            Text(LinkDisplay.title(link))
                .font(.title2.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            summary(link)
        }
        .padding(.vertical, 6)
        .textSelection(.enabled)
    }

    @ViewBuilder private func summary(_ link: StashAPI.Link) -> some View {
        if let summary = link.summary, !summary.isEmpty {
            Text(summary)
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } else if link.enrichedAt == nil {
            Label("Summary on its way", systemImage: "ellipsis")
                .font(.subheadline)
                .foregroundStyle(.tertiary)
        }
    }

    @ViewBuilder private func details(_ link: StashAPI.Link) -> some View {
        LabeledContent("Space") {
            if let space = link.space {
                SpaceLabel(name: space.name, color: space.color)
            } else {
                Text("None")
            }
        }
        LabeledContent("Tags") {
            Text(link.tags.isEmpty ? "None" : link.tags.joined(separator: ", "))
                .multilineTextAlignment(.trailing)
        }
        LabeledContent("Saved") {
            Text(savedLine(link))
                .multilineTextAlignment(.trailing)
        }
        LabeledContent("Status", value: LinkDisplay.status(link.status))
    }

    @ViewBuilder private func actions(_ link: StashAPI.Link) -> some View {
        Section {
            ForEach(model.commandTargets, id: \.id) { device in
                OpenOnDeviceButton(link: link, device: device, model: model)
                    .accessibilityIdentifier("open-on-\(device.id.rawValue)")
            }
            if let url = LinkDisplay.url(link) {
                Button {
                    Clipboard.copy(url)
                    model.copied()
                } label: {
                    Label("Copy link", systemImage: "doc.on.doc")
                }
                .accessibilityIdentifier("detail-copy")
            }
        }
    }

    /// Open first and widest: it is why the person came. Done and Share beside it.
    private func actionBar(_ link: StashAPI.Link) -> some View {
        FloatingGlassBar {
            Button {
                open(link)
            } label: {
                Label("Open", systemImage: "safari")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .accessibilityIdentifier("detail-open")
            LinkDoneButton(link: link, model: model)
                .labelStyle(.iconOnly)
                .buttonStyle(.glass)
                .accessibilityIdentifier("detail-done")
            if let url = LinkDisplay.url(link) {
                ShareLink(item: url) {
                    Label("Share", systemImage: "square.and.arrow.up")
                        .labelStyle(.iconOnly)
                }
                .buttonStyle(.glass)
            }
        }
    }

    private func savedLine(_ link: StashAPI.Link) -> String {
        let when = link.createdAt.formatted(.relative(presentation: .named))
        guard let device = model.device(link.sourceDeviceId) else {
            return when
        }
        return "\(when) from \(device.name)"
    }

    private func open(_ link: StashAPI.Link) {
        guard let url = LinkDisplay.url(link) else {
            return
        }
        openLink(url)
        Task { await model.markOpened(link) }
    }
}

extension View {
    /// Tight gaps between a list's sections on iPhone; macOS lists have no such setting.
    @ViewBuilder func compactSections() -> some View {
        #if os(iOS)
        listSectionSpacing(.compact)
        #else
        self
        #endif
    }

    /// No tab bar under a link's screen: its own Open, Done and Share sit at the bottom instead.
    @ViewBuilder func hidesTabBar() -> some View {
        #if os(iOS)
        toolbarVisibility(.hidden, for: .tabBar)
        #else
        self
        #endif
    }

    /// An inline title on iPhone; macOS, where `swift test` builds, has no such mode.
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
