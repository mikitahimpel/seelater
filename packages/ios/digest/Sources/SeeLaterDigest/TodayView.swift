import SeeLaterAPI
import SeeLaterPlatform
import SeeLaterUI
import SwiftUI

/// Today's stack. `destinations` registers the screens a pushed link can open in turn (the app
/// passes the links package's), and `banner` is an optional card above the picks.
public struct TodayView<Detail: View, Destinations: ViewModifier, Banner: View>: View {
    let model: TodayModel
    let detail: ((TodayPick) -> Detail)?
    let destinations: Destinations
    let banner: Banner

    @Environment(\.openURL) private var openURL
    @Environment(\.showAccount) private var showAccount
    @Namespace private var zoom
    @State private var path = NavigationPath()
    @State private var sinking: Set<LinkID> = []

    public init(
        model: TodayModel,
        detail: @escaping (TodayPick) -> Detail,
        destinations: Destinations,
        @ViewBuilder banner: () -> Banner
    ) {
        self.model = model
        self.detail = detail
        self.destinations = destinations
        self.banner = banner()
    }

    private static var sideMargin: CGFloat { 20 }
    private static var bottomMargin: CGFloat { 72 }

    public var body: some View {
        NavigationStack(path: $path) {
            list
                .modifier(destinations)
        }
        .hidesTabBar(whilePushed: !path.isEmpty)
    }

    private var list: some View {
        List {
            banner
                .listRowInsets(rowInsets(top: 4, bottom: 12))
                .listRowSeparator(.hidden)
            if showsPlaceholder {
                TodayPlaceholder()
                    .transition(.identity)
            }
            if let today = model.today, !today.isEmpty || today.finished > 0 {
                content(today)
            }
        }
        .listStyle(.plain)
        .contentMargins(.bottom, Self.bottomMargin, for: .scrollContent)
        .animation(.spring(duration: 0.4, bounce: 0), value: model.today?.picks.map(\.id))
        .skeletonHandoff(value: showsPlaceholder)
        .overlay { emptyState }
        .noticeCapsule(undoNotice, identifier: "today-notice")
        .sensoryFeedback(.success, trigger: model.doneCount)
        .sensoryFeedback(.selection, trigger: model.undoneCount)
        .wellRefresh { [model] in
            await model.reload()
        }
        .rootNavigationTitle(
            TodayGreeting.text(at: AppClock.now),
            subtitle: model.today?.subtitle ?? LoadingPlaceholderText.reservedSubtitle
        )
        .accountToolbarButton(showAccount)
        .navigationDestination(for: TodayPick.self) { pick in
            detailScreen(pick)
        }
        .task {
            if !model.isLoaded {
                await model.reload()
            }
        }
    }

    private var showsPlaceholder: Bool {
        model.today == nil && !model.isLoaded && model.failure == nil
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
            Text("Offline. Picked \(AppClock.relative(today.takenAt)).")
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

    private var undoNotice: NoticeCapsuleContent? {
        model.notice.map { notice in
            NoticeCapsuleContent(
                id: notice.id,
                message: notice.message,
                systemImage: "checkmark.circle",
                undoIdentifier: "undo-done",
                undo: { Task { await model.undoDone() } }
            )
        }
    }

    private func doneButton(_ pick: TodayPick) -> some View {
        Button {
            finish(pick)
        } label: {
            Label("Done", systemImage: "checkmark")
        }
    }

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
            }
        }
    }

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

extension TodayView where Detail == EmptyView, Destinations == EmptyModifier, Banner == EmptyView {
    public init(model: TodayModel) {
        self.model = model
        self.detail = nil
        self.destinations = EmptyModifier()
        self.banner = EmptyView()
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
