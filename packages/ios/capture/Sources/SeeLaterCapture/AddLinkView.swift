import SeeLaterUI
import SwiftUI

public struct AddLinkView: View {
    private static let fieldOnlyHeight: CGFloat = 190
    private static let withPasteHeight: CGFloat = 240

    let model: AddLinkModel
    let clipboardHasLink: Bool
    let close: () -> Void

    @FocusState private var fieldFocused: Bool
    @State private var saveCount = 0

    public init(model: AddLinkModel, clipboardHasLink: Bool, close: @escaping () -> Void) {
        self.model = model
        self.clipboardHasLink = clipboardHasLink
        self.close = close
    }

    private var offersPaste: Bool {
        clipboardHasLink && model.text.isEmpty
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section {
                    field
                    if offersPaste {
                        pasteButton
                    }
                } footer: {
                    if case .failed(let message) = model.phase {
                        Label(message, systemImage: "exclamationmark.triangle")
                    }
                }
            }
            .contentMargins(.top, 4, for: .scrollContent)
            .navigationTitle("Add a link")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel, action: close)
                        .accessibilityIdentifier("add-link-close")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(model.phase == .saving ? "Saving…" : "Save", role: .confirm) {
                        Task { await save() }
                    }
                    .disabled(!model.canSave)
                    .accessibilityIdentifier("add-link-save")
                }
            }
        }
        .animation(.smooth(duration: 0.25), value: offersPaste)
        .presentationDetents([.height(offersPaste ? Self.withPasteHeight : Self.fieldOnlyHeight)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Self.sheetBackground)
        .tint(.primary)
        .sensoryFeedback(.success, trigger: saveCount)
        .task { fieldFocused = !clipboardHasLink }
    }

    private static var sheetBackground: Color {
        #if os(iOS)
        Color(uiColor: .systemGroupedBackground)
        #else
        Color(nsColor: .windowBackgroundColor)
        #endif
    }

    private var field: some View {
        TextField("Paste or type a link", text: Bindable(model).text)
            .focused($fieldFocused)
            .seeLaterTextEntryTraits()
            .submitLabel(.done)
            .onSubmit { Task { await save() } }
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
        .labelStyle(.titleOnly)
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
    @ViewBuilder
    fileprivate func seeLaterTextEntryTraits() -> some View {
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
