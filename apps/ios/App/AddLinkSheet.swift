import SeeLaterCapture
import SeeLaterPlatform
import SwiftUI

struct AddLinkSheet: View {
    @State private var model: AddLinkModel
    @State private var clipboardHasLink: Bool?
    let pasteboard: any PasteboardLinkDetecting
    let close: () -> Void

    init(
        saver: any LinkSaving,
        pasteboard: any PasteboardLinkDetecting,
        previewer: any LinkPreviewing,
        close: @escaping () -> Void
    ) {
        _model = State(initialValue: AddLinkModel(saver: saver, previewer: previewer))
        self.pasteboard = pasteboard
        self.close = close
    }

    var body: some View {
        AddLinkView(
            model: model,
            clipboardHasLink: clipboardHasLink,
            close: close
        )
        .task {
            clipboardHasLink = await pasteboard.hasLink()
        }
    }
}
