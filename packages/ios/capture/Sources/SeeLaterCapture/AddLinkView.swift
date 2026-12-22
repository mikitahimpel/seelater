import SeeLaterPlatform
import SeeLaterUI
import SwiftUI

public struct AddLinkView: View {
    private static let closeDelay: Duration = .milliseconds(550)
    private static let fieldRadius: CGFloat = 16
    private static let baseHeight: CGFloat = 200
    private static let previewHeight: CGFloat = 84
    private static let errorHeight: CGFloat = 32

    let model: AddLinkModel
    let clipboardHasLink: Bool
    let close: () -> Void

    @FocusState private var fieldFocused: Bool
    @State private var saveCount = 0
    @State private var failureCount = 0
    @State private var confirmed = false

    public init(
        model: AddLinkModel,
        clipboardHasLink: Bool,
        close: @escaping () -> Void
    ) {
        self.model = model
        self.clipboardHasLink = clipboardHasLink
        self.close = close
    }

    private var offersPaste: Bool {
        clipboardHasLink && model.text.isEmpty
    }

    private var failureMessage: String? {
        if case .failed(let message) = model.phase {
            return message
        }
        return nil
    }

    public var body: some View {
        cardLayout
            .presentationDragIndicator(.visible)
            .presentationBackground(Self.sheetBackground)
            .tint(.primary)
            .sensoryFeedback(.success, trigger: saveCount)
            .sensoryFeedback(.error, trigger: failureCount)
            .task(id: model.link) { await model.loadPreview(for: model.link) }
            .task { fieldFocused = !clipboardHasLink }
    }

    private static var sheetBackground: Color {
        #if os(iOS)
        Color(uiColor: .systemGroupedBackground)
        #else
        Color(nsColor: .windowBackgroundColor)
        #endif
    }

    private static var fieldBackground: Color {
        #if os(iOS)
        Color(uiColor: .secondarySystemGroupedBackground)
        #else
        Color(nsColor: .controlBackgroundColor)
        #endif
    }

    private var cardLayout: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Add a link").font(.title3.weight(.semibold))
                Spacer()
                Button(role: .close, action: close) {
                    Label("Cancel", systemImage: "xmark")
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .labelStyle(.iconOnly)
                .accessibilityIdentifier("add-link-close")
            }
            fieldRow
            if let link = model.link {
                AddLinkPreviewCard(link: link, preview: model.preview)
                    .padding(.horizontal, 4)
                    .transition(.blurReplace)
            }
            if let failureMessage {
                failureLabel(failureMessage)
            }
            saveButton
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 16)
        .animation(.smooth(duration: 0.3), value: model.link)
        .animation(.smooth(duration: 0.3), value: failureMessage)
        .presentationDetents([.height(cardHeight)])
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
        .padding(.horizontal, 14)
        .frame(minHeight: 52)
        .background(Self.fieldBackground, in: .rect(cornerRadius: Self.fieldRadius))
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
        Button {
            Task { await save() }
        } label: {
            ZStack {
                if confirmed {
                    Label("Saved", systemImage: "checkmark").transition(.blurReplace)
                } else {
                    Text(model.phase == .saving ? "Saving…" : "Save").transition(.blurReplace)
                }
            }
        }
        .buttonStyle(.solid)
        .disabled(!model.canSave && !confirmed)
        .animation(.smooth(duration: 0.25), value: confirmed)
        .accessibilityIdentifier("add-link-save")
    }

    private var cardHeight: CGFloat {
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
        .labelStyle(.titleOnly)
        .accessibilityIdentifier("add-link-paste")
    }

    private func failureLabel(_ message: String) -> some View {
        Label(message, systemImage: "exclamationmark.triangle")
            .font(.subheadline)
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
