import StashAPI
import SwiftUI

/// Edits a link's title and tags (`PATCH /links/:id`), in a sheet with Cancel and Save.
struct LinkEditView: View {
    let link: StashAPI.Link
    let model: LinksModel

    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var tags: [String]
    @State private var newTag = ""
    @State private var isSaving = false
    @FocusState private var focusesNewTag: Bool

    init(link: StashAPI.Link, model: LinksModel) {
        self.link = link
        self.model = model
        _title = State(initialValue: link.title ?? "")
        _tags = State(initialValue: link.tags)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Title") {
                    TextField(LinkDisplay.host(link.url), text: $title, axis: .vertical)
                        .lineLimit(1...4)
                        .accessibilityIdentifier("edit-title")
                }
                Section {
                    ForEach(tags, id: \.self) { tag in
                        Text(tag)
                    }
                    .onDelete { offsets in
                        tags.remove(atOffsets: offsets)
                    }
                    TextField("Add a tag", text: $newTag)
                        .focused($focusesNewTag)
                        .submitLabel(.done)
                        .autocorrectionDisabled()
                        .lowercaseInput()
                        .onSubmit(addTag)
                        .accessibilityIdentifier("edit-new-tag")
                } header: {
                    Text("Tags")
                } footer: {
                    Text("Swipe a tag to remove it.")
                }
            }
            .navigationTitle("Edit link")
            .navigationBarTitleDisplayModeInline()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(isSaving)
                        .accessibilityIdentifier("edit-save")
                }
            }
            .interactiveDismissDisabled(isSaving)
        }
    }

    private func addTag() {
        let cleaned = LinkEdit.cleanTags(tags + [newTag])
        tags = cleaned
        newTag = ""
        focusesNewTag = true
    }

    private func save() {
        // A tag typed but not yet added counts: Save means "keep what I see".
        let allTags = tags + [newTag]
        isSaving = true
        Task {
            let saved = await model.edit(link, title: title, tags: allTags)
            isSaving = false
            if saved {
                dismiss()
            }
        }
    }
}

extension View {
    /// No automatic capital: tags are lower case. macOS has no such setting.
    @ViewBuilder func lowercaseInput() -> some View {
        #if os(iOS)
        textInputAutocapitalization(.never)
        #else
        self
        #endif
    }
}
