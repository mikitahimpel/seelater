import StashAPI
import StashUI
import SwiftUI

/// Today: a few links picked for today from the week's digest and the Inbox, how long they take,
/// how many came in since yesterday and how much of the day is read. A pick opens its link's
/// screen, zooming out of its cover (or the browser, without `detail`); swipe right for Done,
/// and it sinks into the well. The motion is StashUI's well kit. Offline, it shows the last
/// snapshot and says when it was taken.
public struct TodayView<Detail: View>: View {
    let model: TodayModel
    let detail: ((TodayPick) -> Detail)?
    /// Lets the owner of the link screens add their navigation destinations to Today's stack, so
    /// what a pushed screen links to (More like this) has somewhere to go.
    let stackDestinations: (AnyView) -> AnyView

    @Environment(\.openURL) private var openURL
    @Environment(\.showAccount) private var showAccount
    @Namespace private var zoom
    /// The pick whose screen is open.
    /// The screens pushed: a pick, then whatever its screen links to. A value path, because a
    /// link inside a screen opened by `navigationDestination(item:)` could not push.
    @State private var path = NavigationPath()
    /// Picks on their way into the well: they finish their fall before they leave the list.
    @State private var sinking: Set<LinkID> = []

    /// `detail` makes a pick's link screen; without it a pick opens in the browser.
    public init(
        model: TodayModel,
        detail: @escaping (TodayPick) -> Detail,
        stackDestinations: @escaping (AnyView) -> AnyView = { $0 }
    ) {
        self.model = model
        self.detail = detail
        self.stackDestinations = stackDestinations
    }

    /// The space at either side of the cards.
    private static var sideMargin: CGFloat { 20 }
    /// The space under the last row, in points: about the floating tab bar's height.
    private static var bottomMargin: CGFloat { 72 }

    public var body: some View {
        NavigationStack(path: $path) {
            stackDestinations(AnyView(list))
        }
        // A link's page has its own Open, Done and Share at the bottom instead of the tab bar.
        .hidesTabBar(whilePushed: !path.isEmpty)
    }

    private var list: some View {
        List {
            // Caught up, the full progress line stays over the well.
            if let today = model.today, !today.isEmpty || today.finished > 0 {
                content(today)
            }
        }
        .listStyle(.plain)
        // Room below the last row, so the footer scrolls clear of the floating tab bar.
        .contentMargins(.bottom, Self.bottomMargin, for: .scrollContent)
        .animation(.spring(duration: 0.4, bounce: 0), value: model.today?.picks.map(\.id))
        .overlay { emptyState }
        .wellRefresh { [model] in
            await model.reload()
        }
        .photosStyleHeader(
            title: TodayGreeting.text(at: Date()),
            subtitle: model.today?.subtitle
        ) {
            if let showAccount {
                AccountButton(action: showAccount)
            }
        }
        .navigationDestination(for: TodayPick.self) { pick in
            detailScreen(pick)
        }
        .task {
            if !model.isLoaded {
                await model.reload()
            }
        }
    }

    @ViewBuilder private func content(_ today: Today) -> some View {
        if model.isShowingSnapshot {
            offlineLine(today)
        }
        if today.finished > 0 {
            TodayProgress(today: today)
                .listRowInsets(rowInsets(top: 4, bottom: 16))
                .listRowSeparator(.hidden)
                .transition(.opacity)
        }
        ForEach(Array(today.picks.enumerated()), id: \.element.id) { index, pick in
            row(pick, isLead: index == 0, isNew: today.isNewSinceYesterday(pick))
                .wellDropIn(order: index)
        }
        if !today.isEmpty {
            footer
                .wellDropIn(order: today.picks.count)
        }
    }

    @ViewBuilder private func detailScreen(_ pick: TodayPick) -> some View {
        if let detail {
            #if os(iOS)
            detail(pick)
                .navigationTransition(.zoom(sourceID: pick.id, in: zoom))
            #else
            detail(pick)
            #endif
        }
    }

    private var footer: some View {
        Text("Picked from this week's digest and your Inbox.")
            .textStyle(.meta)
            .foregroundStyle(.tertiary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .listRowInsets(rowInsets(top: 12, bottom: 24))
            .listRowSeparator(.hidden)
            .accessibilityIdentifier("today-footer")
    }

    private func rowInsets(top: CGFloat, bottom: CGFloat) -> EdgeInsets {
        EdgeInsets(top: top, leading: Self.sideMargin, bottom: bottom, trailing: Self.sideMargin)
    }

    private func offlineLine(_ today: Today) -> some View {
        Label {
            Text("Offline. Picked \(today.takenAt, format: .relative(presentation: .named)).")
        } icon: {
            Image(systemName: "wifi.slash")
        }
        .textStyle(.meta)
        .foregroundStyle(.secondary)
        .listRowInsets(rowInsets(top: 4, bottom: 8))
        .listRowSeparator(.hidden)
        .accessibilityIdentifier("today-offline")
    }

    private func row(_ pick: TodayPick, isLead: Bool, isNew: Bool) -> some View {
        let zoomSource = detail == nil ? nil : zoom
        return Button {
            open(pick)
        } label: {
            if isLead {
                TodayLeadCard(pick: pick, isNewSinceYesterday: isNew, zoom: zoomSource)
            } else {
                TodayRow(pick: pick, isNewSinceYesterday: isNew, zoom: zoomSource)
            }
        }
        .buttonStyle(.coverPress)
        .sinkIntoWell(isPresented: !sinking.contains(pick.id)) {
            Task {
                await model.markDone(pick)
                sinking.remove(pick.id)
            }
        }
        .listRowInsets(isLead ? rowInsets(top: 8, bottom: 20) : rowInsets(top: 10, bottom: 10))
        .listRowSeparator(.hidden)
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            doneButton(pick)
                .tint(.gray)
        }
        .contextMenu {
            Button {
                open(pick)
            } label: {
                Label("Open", systemImage: "safari")
            }
            doneButton(pick)
            if let url = URL(string: pick.url) {
                ShareLink(item: url) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
            }
        }
        .accessibilityIdentifier("today-\(pick.id.rawValue)")
    }

    private func doneButton(_ pick: TodayPick) -> some View {
        Button {
            finish(pick)
        } label: {
            Label("Done", systemImage: "checkmark")
        }
    }

    /// Done: the pick sinks into the well (a tick per step, a success at the bottom), then
    /// leaves the list and fills its place in the day's progress.
    private func finish(_ pick: TodayPick) {
        sinking.insert(pick.id)
    }

    @ViewBuilder private var emptyState: some View {
        if model.today?.isEmpty ?? true {
            if let failure = model.failure, model.today == nil {
                ContentUnavailableView {
                    Label("Can't load Today", systemImage: "wifi.exclamationmark")
                } description: {
                    Text(failure.message)
                } actions: {
                    Button("Try again") {
                        Task { await model.reload() }
                    }
                    .buttonStyle(.bordered)
                }
            } else if let today = model.today, today.isCaughtUp {
                TodayCaughtUp(finished: today.finished)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            } else if model.isLoaded || model.today != nil {
                ContentUnavailableView {
                    Label("Nothing waiting", systemImage: "sun.horizon")
                } description: {
                    Text("Share a page to SeeLater from any app, and it comes back here when "
                        + "there is time for it.")
                }
                .accessibilityIdentifier("today-empty")
            } else {
                ProgressView()
            }
        }
    }

    /// The link's screen when there is one, zooming out of the cover; else the browser.
    private func open(_ pick: TodayPick) {
        if detail != nil {
            path.append(pick)
            return
        }
        guard let url = URL(string: pick.url) else {
            return
        }
        openURL(url)
        Task { await model.markOpened(pick) }
    }
}

extension TodayView where Detail == EmptyView {
    /// Today on its own: a pick opens in the browser.
    public init(model: TodayModel) {
        self.model = model
        self.detail = nil
        self.stackDestinations = { $0 }
    }
}

#Preview("Today") {
    TodayView(model: TodayModel(service: SampleDigestService()))
}

#Preview("Today, empty") {
    TodayView(model: TodayModel(service: SampleDigestService.empty()))
}

#Preview("Today, offline") {
    let service = SampleDigestService()
    Task { await service.fail(with: .unreachable) }
    return TodayView(model: TodayModel(service: service, cached: SampleDigestService.today))
}
