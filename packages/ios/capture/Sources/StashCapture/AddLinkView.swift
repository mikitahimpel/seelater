import StashUI
import SwiftUI

/// The sheet behind the Inbox's "+": a field for the address, a Paste button (the system's, so
/// iOS asks nothing), and Save at the bottom. It closes itself once the link is queued.
public struct AddLinkView: View {
    let model: AddLinkModel
    /// Whether the clipboard holds a link, so Paste can say it is worth a tap.
    let clipboardHasLink: Bool
    let close: () -> Void

    @FocusState private var fieldFocused: Bool
    @State private var saveCount = 0

    public init(model: AddLinkModel, clipboardHasLink: Bool, close: @escaping () -> Void) {
        self.model = model
        self.clipboardHasLink = clipboardHasLink
        self.close = close
    }

    public var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                field
                HStack(spacing: 12) {
                    pasteButton
                    if clipboardHasLink, model.text.isEmpty {
                        Text("You copied a link.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                if case .failed(let message) = model.phase {
                    Label(message, systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .navigationTitle("Add a link")
            .navigationBarTitleDisplayModeInline()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark", action: close)
                        .accessibilityIdentifier("add-link-close")
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    Task { await save() }
                } label: {
                    Text(model.phase == .saving ? "Saving…" : "Save")
                }
                .buttonStyle(.solid)
                .disabled(!model.canSave)
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
                .accessibilityIdentifier("add-link-save")
            }
        }
        .tint(.primary)
        .sensoryFeedback(.success, trigger: saveCount)
        .task { fieldFocused = !clipboardHasLink }
    }

    private var field: some View {
        TextField("Paste or type a link", text: Bindable(model).text)
            .focused($fieldFocused)
            .stashTextEntryTraits()
            .submitLabel(.done)
            .onSubmit { Task { await save() } }
            .font(.body)
            .padding(.horizontal, 16)
            .frame(minHeight: 52)
            .background(.fill.tertiary, in: .rect(cornerRadius: 16, style: .continuous))
            .accessibilityIdentifier("add-link-field")
    }

    private var pasteButton: some View {
        PasteButton(payloadType: String.self) { strings in
            guard let pasted = strings.first else {
                return
            }
            Task { @MainActor in
                model.paste(pasted)
            }
        }
        .labelStyle(.titleAndIcon)
        .buttonBorderShape(.capsule)
        .accessibilityIdentifier("add-link-paste")
    }

    private func save() async {
        if await model.save() {
            saveCount += 1
            close()
        }
    }
}

extension View {
    /// A web address field: the URL keyboard, no capitals, no corrections.
    @ViewBuilder
    fileprivate func stashTextEntryTraits() -> some View {
        #if os(iOS)
        keyboardType(.URL)
            .textContentType(.URL)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
        #else
        self
        #endif
    }
}

#Preview("Add a link") {
    AddLinkView(
        model: AddLinkModel(saver: SampleLinkSaver()),
        clipboardHasLink: true,
        close: {}
    )
}
