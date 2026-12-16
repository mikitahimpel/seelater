import SeeLaterPlatform
import SwiftUI

public struct CopiedLinkPasteButton: View {
    let model: CopiedLinkModel

    public init(model: CopiedLinkModel) {
        self.model = model
    }

    public var body: some View {
        PasteButton(payloadType: String.self) { strings in
            let pasted = strings.joined(separator: " ")
            Task { @MainActor in
                await model.save(pasted: pasted)
            }
        }
        .labelStyle(.titleOnly)
        .buttonBorderShape(.capsule)
        .controlSize(.small)
        .tint(.primary)
        .accessibilityLabel("Paste link")
        .accessibilityIdentifier("copied-link-paste")
        .sensoryFeedback(.error, trigger: model.outcome) { _, new in
            new == .failed
        }
    }
}

#Preview("Paste link") {
    CopiedLinkPasteButton(
        model: CopiedLinkModel(
            pasteboard: FakePasteboard(holdsLink: true),
            saver: SampleLinkSaver(),
            defaults: UserDefaults(suiteName: "preview") ?? .standard
        )
    )
}
