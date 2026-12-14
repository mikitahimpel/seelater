import StashAPI
import StashPlatform
import StashUI
import SwiftUI

/// The way to a link's screen in a navigation stack.
struct LinkRoute: Hashable {
    let id: LinkID
}

/// A link in a list, with what can be done to it: tap for its screen (the cover zooms open);
/// swipe right for Done (and Open on the first device that takes it), left for Delete and
/// Share; touch and hold for all of them, Open and Copy link. A row that leaves the list sinks
/// into the well first; one that Undo brings back rises out of it.
struct LinkListRow: View {
    let link: StashAPI.Link
    let model: LinksModel
    /// Whether Done takes this row out of its list (the Inbox) or leaves it (search).
    let doneLeaves: Bool

    @Environment(\.openLink) private var openLink
    @State private var isShown: Bool
    /// What runs once the row is at the bottom of the well.
    @State private var afterSinking: (@MainActor () async -> Void)?

    init(link: StashAPI.Link, model: LinksModel, doneLeaves: Bool = true) {
        self.link = link
        self.model = model
        self.doneLeaves = doneLeaves
        _isShown = State(initialValue: model.restoredID != link.id)
    }

    var body: some View {
        NavigationLink(value: LinkRoute(id: link.id)) {
            LinkRow(link: link)
        }
        .buttonStyle(.coverPress)
        .sinkIntoWell(isPresented: isShown, onSunk: sunk)
        .task {
            // Back with Undo: the row arrived at the bottom of the well; now it rises.
            if !isShown {
                model.restoredRowShown()
                isShown = true
            }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            LinkDoneButton(link: link, action: done)
                .tint(.gray)
            if let device = model.commandTargets.first {
                OpenOnDeviceButton(link: link, device: device, model: model)
                    .tint(.copper)
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            // Without the destructive role: with it the list takes the row away itself, and
            // the row would not sink into the well first.
            LinkDeleteButton(isRoleDestructive: false, action: delete)
                .tint(.red)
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
            LinkDoneButton(link: link, action: done)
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
            LinkDeleteButton(action: delete)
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

    private func done() {
        let link = link
        let model = model
        guard doneLeaves else {
            Task { await model.toggleDone(link) }
            return
        }
        sink { await model.toggleDone(link) }
    }

    private func delete() {
        let link = link
        let model = model
        sink { await model.delete(link) }
    }

    private func sink(then action: @escaping @MainActor () async -> Void) {
        afterSinking = action
        isShown = false
    }

    /// At the bottom: the action takes the row away. If it is still here (the api said no and
    /// the row came back), it rises again.
    private func sunk() {
        guard let action = afterSinking else {
            return
        }
        afterSinking = nil
        Task { @MainActor in
            await action()
            isShown = true
        }
    }
}

/// Done, or Back to Inbox on a done link.
struct LinkDoneButton: View {
    let link: StashAPI.Link
    let action: () -> Void

    var body: some View {
        let isDone = link.status == .done
        Button(action: action) {
            Label(
                isDone ? "Back to Inbox" : "Done",
                systemImage: isDone ? "tray.and.arrow.up" : "checkmark"
            )
        }
    }
}

/// Delete, which offers Undo for a moment.
struct LinkDeleteButton: View {
    var isRoleDestructive = true
    let action: () -> Void

    var body: some View {
        Button(role: isRoleDestructive ? .destructive : nil, action: action) {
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
