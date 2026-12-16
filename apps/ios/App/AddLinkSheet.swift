import StashCapture
import StashPlatform
import SwiftUI

/// The "+" sheet of the Inbox: its model lives as long as the sheet is open, and it asks the
/// clipboard whether a link waits, without reading it.
struct AddLinkSheet: View {
    private static let height: CGFloat = 250

    @State private var model: AddLinkModel
    @State private var clipboardHasLink = false
    let pasteboard: any PasteboardLinkDetecting
    let close: () -> Void

    init(
        saver: any LinkSaving,
        pasteboard: any PasteboardLinkDetecting,
        close: @escaping () -> Void
    ) {
        _model = State(initialValue: AddLinkModel(saver: saver))
        self.pasteboard = pasteboard
        self.close = close
    }

    var body: some View {
        AddLinkView(model: model, clipboardHasLink: clipboardHasLink, close: close)
            .presentationDetents([.height(Self.height)])
            .presentationDragIndicator(.visible)
            .task {
                clipboardHasLink = await pasteboard.hasLink()
            }
    }
}
