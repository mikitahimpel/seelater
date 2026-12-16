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

    @Test func aFailedSaveStaysOpenWithItsReason() async {
        let saver = SampleLinkSaver(result: .failure(.storage("disk")))
        let model = AddLinkModel(saver: saver)
        model.text = "https://example.com"
        #expect(await model.save() == false)
        #expect(model.phase == .failed(CaptureError.storage("disk").localizedDescription))
    }
}

@MainActor
struct CopiedLinkModelTests {
    func makeModel(
        _ pasteboard: FakePasteboard,
        saver: SampleLinkSaver = SampleLinkSaver()
    ) -> CopiedLinkModel {
        let defaults = UserDefaults(suiteName: "copied-\(UUID().uuidString)")!
        return CopiedLinkModel(pasteboard: pasteboard, saver: saver, defaults: defaults)
    }

    @Test func offersACopiedLinkOnce() async {
        let pasteboard = FakePasteboard(holdsLink: true)
        let model = makeModel(pasteboard)
        await model.check()
        #expect(model.isOffered)
        model.dismiss()
        #expect(!model.isOffered)
        await model.check()
        #expect(!model.isOffered, "the same copy is not offered twice")
        pasteboard.copy(holdingLink: true)
        await model.check()
        #expect(model.isOffered, "a new copy is")
    }

    @Test func staysQuietWhenTheClipboardHoldsNoLink() async {
        let model = makeModel(FakePasteboard(holdsLink: false))
        await model.check()
        #expect(!model.isOffered)
    }

    @Test func savingThePastedLinkHandlesTheCopy() async {
        let saver = SampleLinkSaver()
        let model = makeModel(FakePasteboard(holdsLink: true), saver: saver)
        await model.check()
        #expect(await model.save(pasted: "see https://example.com/z") == true)
        #expect(await saver.saved == [URL(string: "https://example.com/z")!])
        #expect(!model.isOffered)
        #expect(model.outcome == .saved)
        await model.check()
        #expect(!model.isOffered)
    }

    @Test func pastedTextWithoutALinkSavesNothing() async {
        let saver = SampleLinkSaver()
        let model = makeModel(FakePasteboard(holdsLink: true), saver: saver)
        #expect(await model.save(pasted: "just words") == false)
        #expect(await saver.saved.isEmpty)
        #expect(model.outcome == .failed)
    }
}
