import SwiftUI

struct SearchField: View {
    @Binding var text: String
    var isFocused: FocusState<Bool>.Binding
    let onSubmit: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            field
            if isFocused.wrappedValue {
                Button("Cancel", action: cancel)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                    .accessibilityIdentifier("search-cancel")
            }
        }
        .animation(.spring(duration: 0.3, bounce: 0), value: isFocused.wrappedValue)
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
        .padding(.horizontal, 10)
        .frame(height: Self.height)
        .background(.fill.tertiary, in: .capsule)
        .background(.background, in: .capsule)
    }

    private static let height: CGFloat = 36

    private func cancel() {
        text = ""
        isFocused.wrappedValue = false
    }
}
