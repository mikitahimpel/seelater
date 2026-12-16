import AppIntents
import Foundation
import SeeLaterCapture
import SeeLaterPlatform

struct SaveToSeeLaterIntent: AppIntent {
    static let title: LocalizedStringResource = "Save link to SeeLater"
    static let description = IntentDescription(
        "Saves a link to SeeLater: the one you give, else the one you copied. It uploads in the background, also when you're offline."
    )

    @Parameter(
        title: "Link",
        description: "The page to save. Leave it empty to use the link on the clipboard.",
        requestValueDialog: "Which link do you want to save?"
    )
    var link: URL?

    @Parameter(title: "Title")
    var linkTitle: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Save \(\.$link) to SeeLater") {
            \.$linkTitle
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let url = link ?? Clipboard.copiedLink() else {
            throw $link.needsValueError("Which link do you want to save?")
        }
        let wiring = try AppServices.wiring.get()
        let receipt: CaptureReceipt
        do {
            receipt = try await wiring.service.save(url: url, title: linkTitle)
        } catch {
            return .result(dialog: "That isn't a web link, so it was not saved.")
        }
        switch receipt {
        case .uploading:
            return .result(dialog: "Saved to SeeLater.")
        case .waitingForSignIn:
            return .result(dialog: "Kept for later. Open SeeLater and sign in to upload it.")
        }
    }
}

struct SeeLaterShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: SaveToSeeLaterIntent(),
            phrases: [
                "Save a link to \(.applicationName)",
                "Save link to \(.applicationName)",
                "Save this to \(.applicationName)",
                "Add a link to \(.applicationName)",
            ],
            shortTitle: "Save link",
            systemImageName: "plus.circle"
        )
    }
}
