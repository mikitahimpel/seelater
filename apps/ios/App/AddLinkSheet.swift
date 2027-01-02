import SeeLaterCapture
import SeeLaterPlatform
import SwiftUI

struct AddLinkSheet: View {
    @State private var model: AddLinkModel
    @State private var clipboardHasLink: Bool?
    let copiedLink: CopiedLinkCache
    let close: () -> Void

    init(
        saver: any LinkSaving,
        copiedLink: CopiedLinkCache,
        previewer: any LinkPreviewing,
        close: @escaping () -> Void
    ) {
        _model = State(initialValue: AddLinkModel(saver: saver, previewer: previewer))
        _clipboardHasLink = State(initialValue: copiedLink.knownAnswer)
        self.copiedLink = copiedLink
        self.close = close
    }

    var body: some View {
        AddLinkView(
            model: model,
            clipboardHasLink: clipboardHasLink,
            close: close
        )
        .task {
            clipboardHasLink = await copiedLink.refresh()
        }
    }
}
