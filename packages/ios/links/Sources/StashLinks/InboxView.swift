import StashAPI
import StashUI
import SwiftUI

/// The Inbox: the links that are not done, newest first, with the New and Done feeds, one space
/// and where links open one menu away. Pull to refresh winds the well; the next page loads as
/// the last row comes on screen. A row zooms open into the link's screen.
///
/// Search is the glass field under the title. Focused with nothing typed it brings in the place
/// to start from (`SearchHome`); once something is typed its results replace the list, and
/// Cancel brings the Inbox back.
public struct InboxView: View {
    /// How long typing must pause before a search runs: fewer requests, no flicker.
    private static let typingPause: Duration = .milliseconds(300)

    /// What the Inbox shows under its header.
    private enum Mode {
        case inbox
        case searchHome
        case searchResults
    }

    @Bindable var model: LinksModel

    @Namespace private var covers
    @Environment(\.showAccount) private var showAccount
    @FocusState private var isSearchFocused: Bool
    @State private var chipTaps = 0
    @State private var path = NavigationPath()

    public init(model: LinksModel) {
        _model = Bindable(model)
    }

    private var trimmedQuery: String {
        model.query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var mode: Mode {
        if !trimmedQuery.isEmpty {
            return .searchResults
        }
        return isSearchFocused ? .searchHome : .inbox
    }

    public var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                inboxList
                    .accessibilityHidden(mode != .inbox)
                if mode == .searchHome {
                    SearchHome(model: model, search: search)
                        .background(.background)
                        .transition(.opacity.combined(with: .offset(y: 24)))
                }
                if mode == .searchResults {
                    SearchResults(model: model, search: search) { chipTaps += 1 }
                        .transition(.opacity)
                }
            }
            .animation(.smooth(duration: 0.25), value: mode)
            .photosStyleHeader(title: model.feed.kind.title, subtitle: subtitle) {
                feedMenu
                if let showAccount {
                    AccountButton(action: showAccount)
                }
            } accessory: {
                SearchField(text: $model.query, isFocused: $isSearchFocused) {
                    model.rememberSearch(model.query)
                }
            }
            .linkDestinations(model: model, zoom: covers)
            .linkNotices(model)
            .task {
                if !model.feed.isLoaded {
                    await model.reload()
                }
            }
            .task(id: model.query) {
                try? await Task.sleep(for: Self.typingPause)
                guard !Task.isCancelled else {
                    return
                }
                await model.search()
            }
        }
        .sensoryFeedback(.selection, trigger: chipTaps)
        .hidesTabBar(whilePushed: !path.isEmpty)
        .linkBrowser()
    }

    /// Runs `term` as if it was typed: from a recent search or a tag.
    private func search(_ term: String) {
        chipTaps += 1
        model.query = term
        model.rememberSearch(term)
    }

    private var inboxList: some View {
        List {
            if let failure = model.failure, !model.feed.links.isEmpty, model.notice == nil {
                FailureLine(failure: failure)
            }
            ForEach(Array(model.feed.links.enumerated()), id: \.element.id) { order, link in
                LinkListRow(link: link, model: model)
                    .wellDropIn(order: order)
                    .listRowSeparator(.hidden, edges: order == 0 ? .top : [])
                    .onAppear { loadMoreIfLast(link) }
            }
            if model.feed.hasMore {
                nextPageRow
                    .frame(maxWidth: .infinity)
                    .listRowSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .animation(.default, value: model.feed.links.map(\.id))
        .overlay { emptyState }
        .wellRefresh { await model.reload() }
    }

    /// What the header says under the title: the space and how many links are loaded ("24+" while
    /// more pages wait), or nothing before the first page.
    private var subtitle: String? {
        guard model.feed.isLoaded else {
            return model.feed.space
        }
        let count = model.feed.links.count
        let links = "\(count)\(model.feed.hasMore ? "+" : "") \(count == 1 ? "link" : "links")"
        guard let space = model.feed.space else {
            return links
        }
        return "\(space) · \(links)"
    }

    /// Where the next page comes in: a spinner that asks for it when it comes on screen, or
    /// Try again after that failed.
    @ViewBuilder private var nextPageRow: some View {
        if model.loadMoreFailed {
            Button("Try again") {
                Task { await model.loadMore() }
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier("load-more-retry")
        } else {
            ProgressView()
                .onAppear {
                    Task { await model.loadMore() }
                }
        }
    }

    /// The feed, the space and where links open. The button fills in while a space is chosen,
    /// so a filtered Inbox never passes for the whole one.
    private var feedMenu: some View {
        Menu {
            Picker("Show", selection: feedSelection) {
                ForEach(FeedKind.allCases) { kind in
                    Label(kind.title, systemImage: kind.systemImage)
                        .tag(kind)
                }
            }
            if !model.spaces.isEmpty {
                Picker(selection: spaceSelection) {
                    Label("All spaces", systemImage: "square.stack")
                        .tag(SpaceName?.none)
                    ForEach(model.spaces, id: \.name) { space in
                        Text(space.name)
                            .tag(SpaceName?.some(space.name))
                    }
                } label: {
                    Label("Space", systemImage: "square.on.square")
                    Text(model.feed.space ?? "All spaces")
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier("space-menu")
            }
            Divider()
            LinkOpeningPicker()
        } label: {
            Label("Show", systemImage: filterSymbol)
        }
        .sensoryFeedback(.selection, trigger: model.feed.kind)
        .sensoryFeedback(.selection, trigger: model.feed.space)
        .accessibilityIdentifier("feed-menu")
    }

    private var filterSymbol: String {
        model.feed.space == nil
            ? "line.3.horizontal.decrease"
            : "line.3.horizontal.decrease.circle.fill"
    }

    private var spaceSelection: Binding<SpaceName?> {
        Binding(
            get: { model.feed.space },
            set: { space in
                Task { await model.show(space: space) }
            }
        )
    }

    private var feedSelection: Binding<FeedKind> {
        Binding(
            get: { model.feed.kind },
            set: { kind in
                Task { await model.show(kind) }
            }
        )
    }

    @ViewBuilder private var emptyState: some View {
        if model.feed.links.isEmpty {
            if let failure = model.failure {
                ContentUnavailableView {
                    Label("Can't load links", systemImage: "wifi.exclamationmark")
                } description: {
                    Text(failure.message)
                } actions: {
                    Button("Try again") {
                        Task { await model.reload() }
                    }
                    .buttonStyle(.bordered)
                }
            } else if model.feed.isLoaded {
                EmptyWell(title: emptyTitle, detail: emptyDetail)
            } else {
                ProgressView()
            }
        }
    }

    private var emptyTitle: String {
        if let space = model.feed.space {
            return "Nothing in \(space)"
        }
        return switch model.feed.kind {
        case .inbox:
            "Inbox is empty"
        case .new:
            "Nothing new"
        case .done:
            "Nothing done yet"
        }
    }

    private var emptyDetail: String {
        switch model.feed.kind {
        case .inbox, .new:
            "Share a page to SeeLater from any app, tap + below, or ask Siri to save a link."
        case .done:
            "Swipe a link to the right to mark it done."
        }
    }

    private func loadMoreIfLast(_ link: StashAPI.Link) {
        guard link.id == model.feed.links.last?.id else {
            return
        }
        Task { await model.loadMore() }
    }
}

/// An empty feed: a well to play with while there is nothing to read, then what to do next.
struct EmptyWell: View {
    /// The well's side: large enough to turn with a thumb.
    private static let side: CGFloat = 168

    let title: String
    let detail: String

    var body: some View {
        VStack(spacing: 24) {
            RingRipple(seed: "SeeLater", steps: 6)
                .frame(width: Self.side, height: Self.side)
                .clipShape(.rect(cornerRadius: Self.side * 0.3, style: .continuous))
                .coverRim(RoundedRectangle(cornerRadius: Self.side * 0.3, style: .continuous))
            VStack(spacing: 8) {
                Text(title)
                    .font(.title2.bold())
                Text(detail)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 40)
        .accessibilityElement(children: .contain)
    }
}

/// One quiet line over a list that still shows what it had: the last request failed.
struct FailureLine: View {
    let failure: LinksFailure

    var body: some View {
        Label(failure.message, systemImage: "exclamationmark.triangle")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .listRowSeparator(.hidden)
    }
}

#Preview("Inbox") {
    InboxView(model: LinksModel(service: SampleLinksService(), devices: SampleDevicesService()))
}

#Preview("Inbox, empty") {
    InboxView(model: LinksModel(service: SampleLinksService(links: [])))
}
