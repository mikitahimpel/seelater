import SeeLaterCapture
import SeeLaterPlatform
import SwiftUI

struct AddLinkSheet: View {
    private static let placeholderHeight: CGFloat = 200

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
        Group {
            if let clipboardHasLink {
                AddLinkView(
                    model: model,
                    clipboardHasLink: clipboardHasLink,
                    close: close
                )
            } else {
                Color.clear.presentationDetents([.height(Self.placeholderHeight)])
            }
        }
        .task {
            clipboardHasLink = await pasteboard.hasLink()
        }
    }
}
