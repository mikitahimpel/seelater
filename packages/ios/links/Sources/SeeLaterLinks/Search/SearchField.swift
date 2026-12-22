import SeeLaterUI
import SwiftUI

struct SearchField: View {
    private static let height: CGFloat = HeaderGlassButtonStyle.side
    private static let spacing: CGFloat = 12

    @Binding var text: String
    var isFocused: FocusState<Bool>.Binding
    let isSearching: Bool
    let onSubmit: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GlassEffectContainer(spacing: Self.spacing) {
            HStack(spacing: Self.spacing) {
                field
                if isSearching {
                    closeButton
                        .transition(closeTransition)
                }
            }
        }
        .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0), value: isSearching)
    }

    private var closeTransition: AnyTransition {
        reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity)
    }

    private var field: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField("", text: $text, prompt: Text("Search"))
                .focused(isFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never)
                #endif
                .onSubmit(onSubmit)
                .accessibilityLabel("Search links")
                .accessibilityIdentifier("search-field")
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear text")
                .accessibilityIdentifier("search-clear")
            }
        }
        .padding(.horizontal, 16)
        .frame(height: Self.height)
        .contentShape(.capsule)
        .onTapGesture { isFocused.wrappedValue = true }
        .glassEffect(.regular.interactive(), in: .capsule)
    }

    private var closeButton: some View {
        Button(action: close) {
            Image(systemName: "xmark")
        }
        .buttonStyle(.headerGlass)
        .accessibilityLabel("Close search")
        .accessibilityIdentifier("search-cancel")
    }

    private func close() {
        text = ""
        isFocused.wrappedValue = false
    }
}
