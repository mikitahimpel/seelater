import SeeLaterPlatform
import SeeLaterUI
import SwiftUI

public struct AddLinkView: View {
    private static let closeDelay: Duration = .milliseconds(550)
    private static let baseHeight: CGFloat = 150
    private static let previewHeight: CGFloat = 125
    private static let errorHeight: CGFloat = 80

    let model: AddLinkModel
    let clipboardHasLink: Bool?
    let close: () -> Void

    @FocusState private var fieldFocused: Bool
    @State private var opensForTyping: Bool
    @State private var saveCount = 0
    @State private var failureCount = 0
    @State private var confirmed = false

    public init(
        model: AddLinkModel,
        clipboardHasLink: Bool?,
        close: @escaping () -> Void
    ) {
        self.model = model
        self.clipboardHasLink = clipboardHasLink
        self.close = close
        let opensForTyping = Self.opensForTyping(clipboardHasLink: clipboardHasLink)
        _opensForTyping = State(initialValue: opensForTyping)
    }

    private var offersPaste: Bool {
        clipboardHasLink == true && model.text.isEmpty
    }

    /// With nothing known to paste, the sheet opens large with the keyboard up. The system lifts a
    /// shorter sheet above the keyboard, and the keyboard starts a few frames after the sheet, so
    /// that lift would retarget the rise. Decided once: the detent holds if the clipboard answers
    /// late.
    static func opensForTyping(clipboardHasLink: Bool?) -> Bool {
        clipboardHasLink != true
    }

    private var failureMessage: String? {
        if case .failed(let message) = model.phase {
            return message
        }
        return nil
    }

    public var body: some View {
        formLayout
            .presentationDragIndicator(.visible)
            .presentationBackground(Self.sheetBackground)
            .tint(.primary)
            .sensoryFeedback(.success, trigger: saveCount)
            .sensoryFeedback(.error, trigger: failureCount)
            .task(id: model.link) { await model.loadPreview(for: model.link) }
            .onAppear {
                if opensForTyping {
                    fieldFocused = true
                }
            }
    }

    private static var sheetBackground: Color {
        #if os(iOS)
        Color(uiColor: .systemGroupedBackground)
        #else
        Color(nsColor: .windowBackgroundColor)
        #endif
    }

    private var formLayout: some View {
        NavigationStack {
            Form {
                Section {
                    fieldRow
                }
                if let failureMessage {
                    Section {
                        failureLabel(failureMessage)
                    }
                    .transition(.blurReplace)
                }
                if let link = model.link {
                    Section {
                        AddLinkPreviewCard(link: link, preview: model.preview)
                    }
                    .transition(.blurReplace)
                }
            }
            .contentMargins(.top, 4, for: .scrollContent)
            .scrollDisabled(true)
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
                    saveButton
                }
            }
        }
        .animation(.smooth(duration: 0.3), value: model.link)
        .animation(.smooth(duration: 0.3), value: failureMessage)
        .animation(.smooth(duration: 0.2), value: offersPaste)
        .presentationDetents(opensForTyping ? [.large] : [.height(formHeight)])
    }

    private var fieldRow: some View {
        HStack(spacing: 10) {
            leadingIcon
            field
            if offersPaste {
                pasteButton
            } else if !model.text.isEmpty {
                Button {
                    model.text = ""
                    fieldFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear")
            }
        }
    }

    @ViewBuilder private var leadingIcon: some View {
        if let link = model.link {
            SiteFavicon(pageURL: link.absoluteString, side: 22)
        } else {
            Image(systemName: "link")
                .font(.body.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(width: 22, height: 22)
        }
    }

    private var saveButton: some View {
        Button(role: .confirm) {
            Task { await save() }
        } label: {
            if confirmed {
                Label("Saved", systemImage: "checkmark")
            } else {
                Text(model.phase == .saving ? "Saving…" : "Save")
            }
        }
        .disabled(!model.canSave && !confirmed)
        .accessibilityIdentifier("add-link-save")
    }

    private var formHeight: CGFloat {
        var height = Self.baseHeight
        height += model.link == nil ? 0 : Self.previewHeight
        height += failureMessage == nil ? 0 : Self.errorHeight
        return height
    }

    private var field: some View {
        TextField("Paste or type a link", text: Bindable(model).text)
            .focused($fieldFocused)
            .seeLaterTextEntryTraits()
            .submitLabel(.go)
            .onSubmit { Task { await save() } }
            .onChange(of: model.text) { model.edited() }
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
        .tint(.primary)
        .accessibilityIdentifier("add-link-paste")
    }

    private func failureLabel(_ message: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "exclamationmark.triangle")
            Text(message).fixedSize(horizontal: false, vertical: true)
        }
        .font(.subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("add-link-error")
    }

    private func save() async {
        guard await model.save() else {
            if failureMessage != nil {
                failureCount += 1
            }
            return
        }
        saveCount += 1
        confirmed = true
        try? await Task.sleep(for: Self.closeDelay)
        close()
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
