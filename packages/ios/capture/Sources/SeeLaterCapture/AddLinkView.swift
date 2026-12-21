import SeeLaterUI
import SwiftUI

public struct AddLinkView: View {
    private static let sideMargin: CGFloat = 20
    private static let sectionSpacing: CGFloat = 16
    private static let fieldHeight: CGFloat = 52
    private static let fieldRadius: CGFloat = 16
    private static let saveHeight: CGFloat = 52
    private static let disabledOpacity = 0.4
    private static let sheetBottomInset: CGFloat = 0
    private static let fallbackHeight: CGFloat = 260

    let model: AddLinkModel
    let clipboardHasLink: Bool
    let close: () -> Void

    @FocusState private var fieldFocused: Bool
    @State private var saveCount = 0
    @State private var contentHeight = Self.fallbackHeight

    public init(model: AddLinkModel, clipboardHasLink: Bool, close: @escaping () -> Void) {
        self.model = model
        self.clipboardHasLink = clipboardHasLink
        self.close = close
    }

    private var offersPaste: Bool {
        clipboardHasLink && model.text.isEmpty
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Self.sectionSpacing) {
            header
            field
            if offersPaste {
                pasteSuggestion
                    .transition(.opacity)
            }
            if case .failed(let message) = model.phase {
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            saveButton
        }
        .padding(.horizontal, Self.sideMargin)
        .padding(.top, Self.sideMargin)
        .padding(.bottom, Self.sideMargin)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
            contentHeight = height
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .animation(.smooth(duration: 0.25), value: offersPaste)
        .presentationDetents([.height(contentHeight + Self.sheetBottomInset)])
        .presentationDragIndicator(.hidden)
        .tint(.primary)
        .sensoryFeedback(.success, trigger: saveCount)
        .task { fieldFocused = !clipboardHasLink }
    }

    private var header: some View {
        HStack {
            Text("Add a link")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 12)
            Button("Close", systemImage: "xmark", action: close)
                .buttonStyle(.headerGlass)
                .accessibilityIdentifier("add-link-close")
        }
    }

    private var field: some View {
        HStack(spacing: 10) {
            Image(systemName: "link")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField("Paste or type a link", text: Bindable(model).text)
                .focused($fieldFocused)
                .seeLaterTextEntryTraits()
                .submitLabel(.done)
                .onSubmit { Task { await save() } }
                .font(.body)
                .accessibilityIdentifier("add-link-field")
        }
        .padding(.horizontal, 16)
        .frame(height: Self.fieldHeight)
        .background(.fill.tertiary, in: .rect(cornerRadius: Self.fieldRadius, style: .continuous))
    }

    private var pasteSuggestion: some View {
        HStack(spacing: 12) {
            Text("You copied a link")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            pasteButton
        }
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
        .buttonBorderShape(.capsule)
        .accessibilityIdentifier("add-link-paste")
    }

    private var saveButton: some View {
        Button {
            Task { await save() }
        } label: {
            Text(model.phase == .saving ? "Saving…" : "Save")
                .font(.body.weight(.semibold))
                .foregroundStyle(Self.saveLabel)
                .frame(maxWidth: .infinity, minHeight: Self.saveHeight)
                .background(Self.saveFill, in: .capsule)
        }
        .buttonStyle(.plain)
        .opacity(model.canSave ? 1 : Self.disabledOpacity)
        .disabled(!model.canSave)
        .accessibilityIdentifier("add-link-save")
    }

    // Color.primary renders dimmed inside a presented sheet on iOS 26.
    private static var saveFill: Color {
        #if os(iOS)
        Color(uiColor: .label)
        #else
        Color.primary
        #endif
    }

    private static var saveLabel: Color {
        #if os(iOS)
        Color(uiColor: .systemBackground)
        #else
        Color(nsColor: .windowBackgroundColor)
        #endif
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
