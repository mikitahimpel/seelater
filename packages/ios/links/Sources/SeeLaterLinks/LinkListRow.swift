import SeeLaterAPI
import SeeLaterPlatform
import SeeLaterUI
import SwiftUI

struct LinkRoute: Hashable {
    let id: LinkID
}

struct LinkListRow: View {
    let link: SeeLaterAPI.Link
    let model: LinksModel
    let doneLeaves: Bool

    @Environment(\.openLink) private var openLink
    @State private var isShown: Bool
    @State private var afterSinking: (@MainActor () async -> Void)?

    init(link: SeeLaterAPI.Link, model: LinksModel, doneLeaves: Bool = true) {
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

struct LinkDoneButton: View {
    let link: SeeLaterAPI.Link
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

struct LinkDeleteButton: View {
    var isRoleDestructive = true
    let action: () -> Void

    var body: some View {
        Button(role: isRoleDestructive ? .destructive : nil, action: action) {
            Label("Delete", systemImage: "trash")
        }
    }
}

struct OpenOnDeviceButton: View {
    let link: SeeLaterAPI.Link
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
