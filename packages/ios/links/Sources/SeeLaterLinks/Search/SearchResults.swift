import SeeLaterAPI
import SeeLaterUI
import SwiftUI

struct SearchResults: View {
    @Bindable var model: LinksModel
    let search: (String) -> Void
    let chipRemoved: () -> Void

    private var showsPlaceholder: Bool {
        model.searchResults == nil && model.searchFailure == nil
    }

    private var trimmedQuery: String {
        model.query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        List {
            if let understood = model.understood, understood.phrase == trimmedQuery {
                UnderstoodChips(chips: understood.chips) { part in
                    chipRemoved()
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
            if showsPlaceholder {
                LinkRowsPlaceholder()
                    .transition(.identity)
            }
            ForEach(Array((model.searchResults ?? []).enumerated()), id: \.element.id) {
                order, link in
                LinkListRow(link: link, model: model, doneLeaves: false)
                    .wellDropIn(order: order)
                    .listRowSeparator(.hidden, edges: order == 0 ? .top : [])
            }
        }
        .listStyle(.plain)
        .background(.background)
        .skeletonHandoff(value: showsPlaceholder)
        .overlay { resultsState }
        .accessibilityIdentifier("search-results")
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
        }
    }
}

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
                        .seeLaterText(.body, tone: .secondary)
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
