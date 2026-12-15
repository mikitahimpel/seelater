import SwiftUI

/// Search's field, a Liquid Glass capsule under the title. Clear empties it; Cancel appears
/// while it has focus and empties it and puts the keyboard away, as the system's field does.
struct SearchField: View {
    @Binding var text: String
    var isFocused: FocusState<Bool>.Binding
    let onSubmit: () -> Void

    var body: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                field
                if isFocused.wrappedValue {
                    Button("Cancel", action: cancel)
                        .buttonStyle(.glass)
                        .controlSize(.large)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                        .accessibilityIdentifier("search-cancel")
                }
            }
        }
        .animation(.spring(duration: 0.3, bounce: 0), value: isFocused.wrappedValue)
    }

    private var field: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField("", text: $text, prompt: Text("Links, topics, sites"))
                .focused(isFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never)
                #endif
                .onSubmit(onSubmit)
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
        .glassEffect(.regular.interactive(), in: .capsule)
    }

    /// As tall as a large glass button, so the field and Cancel share one height.
    private static let height: CGFloat = 48

    private func cancel() {
        text = ""
        isFocused.wrappedValue = false
    }
}
