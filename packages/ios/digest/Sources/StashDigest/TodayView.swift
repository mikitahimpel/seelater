import StashAPI
import StashUI
import SwiftUI

/// Today: a few links picked for today from the week's digest and the Inbox, how long they take,
/// and how many came in since yesterday. Tap a link to open it in the browser; swipe right for
/// Done. Offline, it shows the last snapshot and says when it was taken.
public struct TodayView: View {
    let model: TodayModel

    @Environment(\.openURL) private var openURL
    @Environment(\.showAccount) private var showAccount
    /// Counts the links marked done here, for the success haptic.
    @State private var doneCount = 0

    public init(model: TodayModel) {
        self.model = model
    }

    /// The space at either side of the cards, as a large title's own margin.
    private static var sideMargin: CGFloat { 20 }
    /// The space under the last row, in points: about the floating tab bar's height.
    private static var bottomMargin: CGFloat { 72 }

    public var body: some View {
        NavigationStack {
            List {
                if let today = model.today, !today.isEmpty {
                    if model.isShowingSnapshot {
                        offlineLine(today)
                    }
                    ForEach(Array(today.picks.enumerated()), id: \.element.id) { index, pick in
                        row(pick, isLead: index == 0, isNew: today.isNewSinceYesterday(pick))
                    }
                    footer
                }
            }
            .listStyle(.plain)
            // Room below the last row, so the footer scrolls clear of the floating tab bar.
            .contentMargins(.bottom, Self.bottomMargin, for: .scrollContent)
            .animation(.default, value: model.today?.picks.map(\.id))
            .overlay { emptyState }
            .refreshable { await model.reload() }
            .navigationTitle("Today")
            .navigationSubtitle(model.today?.subtitle ?? "")
            #if os(iOS)
            // The large title sits in the bar, beside the Account button, not in a row below.
            .toolbarTitleDisplayMode(.inlineLarge)
            #endif
            .accountToolbarButton(showAccount)
            .sensoryFeedback(.success, trigger: doneCount)
            .task {
                if !model.isLoaded {
                    await model.reload()
                }
            }
        }
    }

    private var footer: some View {
        Text("Picked from this week's digest and your Inbox.")
            .font(.footnote)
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
        .font(.footnote)
        .foregroundStyle(.secondary)
        .listRowInsets(rowInsets(top: 4, bottom: 8))
        .listRowSeparator(.hidden)
        .accessibilityIdentifier("today-offline")
    }

    private func row(_ pick: TodayPick, isLead: Bool, isNew: Bool) -> some View {
        Button {
            open(pick)
        } label: {
            if isLead {
                TodayLeadCard(pick: pick, isNewSinceYesterday: isNew)
            } else {
                TodayRow(pick: pick, isNewSinceYesterday: isNew)
            }
        }
        .buttonStyle(TodayPressStyle())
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
            doneCount += 1
            Task { await model.markDone(pick) }
        } label: {
            Label("Done", systemImage: "checkmark")
        }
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

    private func open(_ pick: TodayPick) {
        guard let url = URL(string: pick.url) else {
            return
        }
        openURL(url)
        Task { await model.markOpened(pick) }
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
