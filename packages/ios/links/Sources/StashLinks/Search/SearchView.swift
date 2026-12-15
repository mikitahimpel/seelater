import StashAPI
import StashUI
import SwiftUI

/// Search over every link, done ones too, by meaning and by words (`GET /search`). It runs a
/// moment after the person stops typing. Before anything is typed it is a place to start from
/// (`SearchHome`). The field is the system's search tab field, by the tab bar.
public struct SearchView: View {
    /// How long typing must pause before a search runs: fewer requests, no flicker.
    private static let typingPause: Duration = .milliseconds(300)

    @Bindable var model: LinksModel
    @Namespace private var covers
    @State private var chipTaps = 0
    @FocusState private var isFocused: Bool
    /// Changes each time the person taps the Search tab while it is open: the field takes focus.
    private let focusRequest: Int

    public init(model: LinksModel, focusRequest: Int = 0) {
        _model = Bindable(model)
        self.focusRequest = focusRequest
    }

    private var trimmedQuery: String {
        model.query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var body: some View {
        NavigationStack {
            content
                .photosStyleHeader(title: "Search") {
                } accessory: {
                    SearchField(text: $model.query, isFocused: $isFocused) {
                        model.rememberSearch(model.query)
                    }
                }
                .linkDestinations(model: model, zoom: covers)
                .linkNotices(model)
                .task(id: model.query) {
                    try? await Task.sleep(for: Self.typingPause)
                    guard !Task.isCancelled else {
                        return
                    }
                    await model.search()
                }
                .onChange(of: focusRequest) {
                    isFocused = true
                }
        }
        .sensoryFeedback(.selection, trigger: chipTaps)
        .linkBrowser()
    }

    /// One container for both states, so the header (and the field's focus in it) outlives the
    /// switch from the home to the results when the first letter is typed.
    private var content: some View {
        ZStack {
            if trimmedQuery.isEmpty {
                SearchHome(model: model, search: search)
            } else {
                results
            }
        }
    }

    /// Runs `term` as if it was typed: from a recent search or a tag.
    private func search(_ term: String) {
        chipTaps += 1
        model.query = term
        model.rememberSearch(term)
    }

    private var results: some View {
        List {
            if let understood = model.understood, understood.phrase == trimmedQuery {
                UnderstoodChips(chips: understood.chips) { part in
                    chipTaps += 1
                    Task { await model.removeUnderstood(part) }
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 8, trailing: 20))
            }
            let showsFailure = model.searchResults?.isEmpty == false && model.notice == nil
            if let failure = model.searchFailure, showsFailure {
                FailureLine(failure: failure)
            }
            ForEach(Array((model.searchResults ?? []).enumerated()), id: \.element.id) {
                order, link in
                // Search shows done links too: Done changes the row, it does not leave.
                LinkListRow(link: link, model: model, doneLeaves: false)
                    .wellDropIn(order: order)
                    .listRowSeparator(.hidden, edges: order == 0 ? .top : [])
            }
        }
        .listStyle(.plain)
        .overlay { resultsState }
    }

    @ViewBuilder private var resultsState: some View {
        if let results = model.searchResults, results.isEmpty, !model.isSearching {
            SearchNoResults(query: trimmedQuery, tags: model.searchSuggestions.tags, search: search)
        } else if model.searchResults == nil, let failure = model.searchFailure {
            ContentUnavailableView {
                Label("Can't search", systemImage: "wifi.exclamationmark")
            } description: {
                Text(failure.message)
            }
        } else if model.searchResults == nil {
            ProgressView()
        }
    }
}

/// Nothing matched: a line to try fewer words, and the tags to start from instead.
struct SearchNoResults: View {
    let query: String
    let tags: [String]
    let search: (String) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("No results for “\(query)”")
                        .font(.title3.bold())
                    Text("Try fewer words, or start from one of your topics.")
                        .stashText(.body, tone: .secondary)
                }
                if !tags.isEmpty {
                    ChipFlow(spacing: 8) {
                        ForEach(tags, id: \.self) { tag in
                            SearchChip(title: tag) { search(tag) }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, SearchHome.margin)
            .padding(.top, 24)
        }
        .background(.background)
        .accessibilityIdentifier("search-no-results")
    }
}

#Preview("Search") {
    SearchView(model: LinksModel(service: SampleLinksService()))
}
