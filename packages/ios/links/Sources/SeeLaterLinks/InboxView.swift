import SeeLaterAPI
import SeeLaterUI
import SwiftUI

public struct InboxView: View {
    private static let typingPause: Duration = .milliseconds(300)

    private enum Mode {
        case inbox
        case searchHome
        case searchResults
    }

    @Bindable var model: LinksModel

    @Namespace private var covers
    @Environment(\.showAccount) private var showAccount
    @State private var isSearchPresented = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
        return isSearchPresented ? .searchHome : .inbox
    }

    private var isSearching: Bool {
        mode != .inbox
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
            .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: mode)
            .rootNavigationTitle(model.feed.kind.title, subtitle: subtitle)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    feedMenu
                }
                if let showAccount {
                    ToolbarItem(placement: .primaryAction) {
                        AccountButton(action: showAccount)
                    }
                }
            }
            .searchable(
                text: $model.query,
                isPresented: $isSearchPresented,
                placement: searchPlacement,
                prompt: "Search"
            )
            .onSubmit(of: .search) {
                model.rememberSearch(model.query)
            }
            .linkDestinations(model: model, zoom: covers)
            .linkNotices(model)
            .task {
                if !model.hasReloaded {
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
        .sensoryFeedback(.impact(flexibility: .soft), trigger: isSearching)
        .hidesTabBar(whilePushed: !path.isEmpty)
        .linkBrowser()
    }

    private var searchPlacement: SearchFieldPlacement {
        #if os(iOS)
        .navigationBarDrawer(displayMode: .automatic)
        #else
        .automatic
        #endif
    }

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
            if showsPlaceholder {
                LinkRowsPlaceholder()
                    .transition(.identity)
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
        .skeletonHandoff(value: showsPlaceholder)
        .wellRefresh { await model.reload() }
    }

    private var showsPlaceholder: Bool {
        !model.feed.isLoaded && model.failure == nil
    }

    private var subtitle: String {
        guard model.feed.isLoaded else {
            return model.feed.space ?? LoadingPlaceholderText.reservedSubtitle
        }
        let count = model.feed.links.count
        let links = "\(count)\(model.feed.hasMore ? "+" : "") \(count == 1 ? "link" : "links")"
        guard let space = model.feed.space else {
            return links
        }
        return "\(space) · \(links)"
    }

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

    private func loadMoreIfLast(_ link: SeeLaterAPI.Link) {
        guard link.id == model.feed.links.last?.id else {
            return
        }
        Task { await model.loadMore() }
    }
}

struct EmptyWell: View {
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
