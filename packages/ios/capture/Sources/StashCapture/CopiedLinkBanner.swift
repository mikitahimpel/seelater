import StashPlatform
import StashUI
import SwiftUI

/// A calm line at the top of Today and the Inbox: "Save the link you copied", with the system's
/// Paste button, which hands over the clipboard without an alert, and a way to dismiss it.
public struct CopiedLinkBanner: View {
    let model: CopiedLinkModel

    public init(model: CopiedLinkModel) {
        self.model = model
    }

    public var body: some View {
        HStack(spacing: 12) {
            texts
            pasteButton
            dismissButton
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: .rect(cornerRadius: 24, style: .continuous))
        .tint(.primary)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("copied-link-banner")
        .modifier(BannerHaptics(outcome: model.outcome))
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Save the link you copied")
                .font(.subheadline.weight(.semibold))
            Text("Tap Paste to keep it.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var pasteButton: some View {
        PasteButton(payloadType: String.self) { strings in
            let pasted = strings.joined(separator: " ")
            Task { @MainActor in
                await model.save(pasted: pasted)
            }
        }
        .labelStyle(.titleOnly)
        .buttonBorderShape(.capsule)
        .accessibilityIdentifier("copied-link-paste")
    }

    private var dismissButton: some View {
        Button {
            model.dismiss()
        } label: {
            Label("Dismiss", systemImage: "xmark")
                .labelStyle(.iconOnly)
                .font(.footnote.weight(.semibold))
                .frame(width: 32, height: 32)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .accessibilityIdentifier("copied-link-dismiss")
    }
}

/// A tick for each way the banner ends.
private struct BannerHaptics: ViewModifier {
    let outcome: CopiedLinkModel.Outcome?

    func body(content: Content) -> some View {
        content
            .sensoryFeedback(trigger: outcome) { _, new in
                Self.feedback(for: new)
            }
    }

    private static func feedback(for outcome: CopiedLinkModel.Outcome?) -> SensoryFeedback? {
        switch outcome {
        case .saved:
            .success
        case .dismissed:
            .impact(weight: .light)
        case .failed:
            .error
        case nil:
            nil
        }
    }
}

#Preview("Copied link") {
    CopiedLinkBanner(
        model: CopiedLinkModel(
            pasteboard: FakePasteboard(holdsLink: true),
            saver: SampleLinkSaver(),
            defaults: UserDefaults(suiteName: "preview") ?? .standard
        )
    )
}
