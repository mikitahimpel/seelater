import StashAPI
import StashPlatform
import StashUI
import SwiftUI

/// The way to a link's screen in a navigation stack.
struct LinkRoute: Hashable {
    let id: LinkID
}

/// A link in a list, with what can be done to it: tap for its screen; swipe right for Done (and
/// Open on the first device that takes it), left for Delete and Share; touch and hold for all of
/// them, Open and Copy link.
struct LinkListRow: View {
    let link: StashAPI.Link
    let model: LinksModel

    @Environment(\.openLink) private var openLink

    init(link: StashAPI.Link, model: LinksModel) {
        self.link = link
        self.model = model
    }

    var body: some View {
        NavigationLink(value: LinkRoute(id: link.id)) {
            LinkRow(link: link)
        }
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            LinkDoneButton(link: link, model: model)
                .tint(.gray)
            if let device = model.commandTargets.first {
                OpenOnDeviceButton(link: link, device: device, model: model)
                    .tint(.copper)
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            LinkDeleteButton(link: link, model: model)
            if let url = LinkDisplay.url(link) {
                ShareLink(item: url) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                .tint(.gray)
            }
        }
        .contextMenu {
            Button(action: open) {
                Label("Open", systemImage: "safari")
            }
            ForEach(model.commandTargets, id: \.id) { device in
                OpenOnDeviceButton(link: link, device: device, model: model)
            }
            LinkDoneButton(link: link, model: model)
            if let url = LinkDisplay.url(link) {
                ShareLink(item: url) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                Button {
                    Clipboard.copy(url)
                    model.copied()
                } label: {
                    Label("Copy link", systemImage: "doc.on.doc")
                }
            }
            Divider()
            LinkDeleteButton(link: link, model: model)
        }
        .accessibilityIdentifier("link-\(link.id.rawValue)")
    }

    private func open() {
        guard let url = LinkDisplay.url(link) else {
            return
        }
        openLink(url)
        Task { await model.markOpened(link) }
    }
}

/// Done, or Not done on a done link.
struct LinkDoneButton: View {
    let link: StashAPI.Link
    let model: LinksModel

    var body: some View {
        let isDone = link.status == .done
        Button {
            Task { await model.toggleDone(link) }
        } label: {
            Label(
                isDone ? "Back to Inbox" : "Done",
                systemImage: isDone ? "tray.and.arrow.up" : "checkmark"
            )
        }
    }
}

/// Delete, which offers Undo for a moment.
struct LinkDeleteButton: View {
    let link: StashAPI.Link
    let model: LinksModel

    var body: some View {
        Button(role: .destructive) {
            Task { await model.delete(link) }
        } label: {
            Label("Delete", systemImage: "trash")
        }
    }
}

/// "Open on <device>": the link opens in a new tab there, in its space.
struct OpenOnDeviceButton: View {
    let link: StashAPI.Link
    let device: Device
    let model: LinksModel

    var body: some View {
        Button {
            Task { await model.open(link, on: device) }
        } label: {
            Label("Open on \(device.name)", systemImage: "laptopcomputer.and.arrow.down")
        }
    }
}
