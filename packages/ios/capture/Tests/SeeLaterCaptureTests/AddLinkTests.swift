import Foundation
import SeeLaterPlatform
import Testing
@testable import SeeLaterCapture

@MainActor
struct AddLinkModelTests {
    @Test func savesTheTypedAddressAsAWebLink() async {
        let saver = SampleLinkSaver()
        let model = AddLinkModel(saver: saver)
        model.text = "example.com/page"
        #expect(model.canSave)
        let kept = await model.save()
        #expect(kept)
        #expect(await saver.saved == [URL(string: "https://example.com/page")!])
        #expect(model.phase == .saved(.uploading))
    }

    @Test func cannotSaveWordsOrAnEmptyField() async {
        let model = AddLinkModel(saver: SampleLinkSaver())
        #expect(!model.canSave)
        model.text = "not a link"
        #expect(!model.canSave)
        #expect(await model.save() == false)
    }

    @Test func pastingTextKeepsItsFirstLink() {
        let model = AddLinkModel(saver: SampleLinkSaver())
        model.paste("Look: https://example.com/x, it is good")
        #expect(model.text == "https://example.com/x")
    }

    @Test func loadsAPreviewOfTheTypedLinkAndDropsItWhenTheLinkGoes() async {
        let page = URL(string: "https://example.com/post")!
        let previewer = SampleLinkPreviewer(previews: [LinkPreview(url: page, title: "Post")])
        let model = AddLinkModel(saver: SampleLinkSaver(), previewer: previewer)
        await model.loadPreview(for: page)
        #expect(model.preview?.title == "Post")
        await model.loadPreview(for: nil)
        #expect(model.preview == nil)
    }

    @Test func aFailedSaveStaysOpenWithItsReason() async {
        let saver = SampleLinkSaver(result: .failure(.storage("disk")))
        let model = AddLinkModel(saver: saver)
        model.text = "https://example.com"
        #expect(await model.save() == false)
        #expect(model.phase == .failed(CaptureError.storage("disk").localizedDescription))
    }
}

struct AddLinkFocusTests {
    @Test func focusesTheFieldOnlyOnceTheSheetHasSettledAndNothingIsToPaste() {
        #expect(AddLinkView.focusIsDue(sheetSettled: true, clipboardHasLink: false))
        #expect(!AddLinkView.focusIsDue(sheetSettled: false, clipboardHasLink: false))
        #expect(!AddLinkView.focusIsDue(sheetSettled: true, clipboardHasLink: true))
        #expect(!AddLinkView.focusIsDue(sheetSettled: true, clipboardHasLink: nil))
    }
}
