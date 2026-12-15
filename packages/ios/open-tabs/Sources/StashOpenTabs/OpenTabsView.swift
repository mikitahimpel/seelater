import StashAPI
import StashUI
import SwiftUI

/// Open now: the tabs open on every device, one section per device (the default), or per topic
/// (the on-device model) or, without it, per site. The tabs are rows under the group's heading; a long group
/// shows its first few and opens in place. The heading's menu has Close all and Save all, with
/// Undo. Tap a tab to open it here; swipe it for Done or Save.
public struct OpenTabsView: View {
    let model: OpenTabsModel

    @State private var expanded: Set<String> = []
    /// Counts pull-to-refresh starts, for their haptic.
    @State private var refreshes = 0

    public init(model: OpenTabsModel) {
        self.model = model
    }

    public var body: some View {
        let groups = model.groups
        NavigationStack {
            List {
                if let failure = model.failure, !model.board.sections.isEmpty {
                    Label(failure.message, systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .listRowSeparator(.hidden)
                }
                if model.filter.olderThanTwoWeeks, !model.visibleRows.isEmpty {
                    CloseOldButton(model: model)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
                ForEach(groups) { group in
                    section(group)
                }
                if groups.isEmpty, model.filter.isActive, !model.board.sections.isEmpty {
                    ContentUnavailableView(
                        "No tabs match",
                        systemImage: "line.3.horizontal.decrease",
                        description: Text("Turn off the filter to see the other tabs.")
                    )
                    .listRowBackground(Color.clear)
                }
            }
            #if os(iOS)
            .listStyle(.insetGrouped)
            .listSectionSpacing(10)
            #endif
            .safeAreaInset(edge: .top, spacing: 0) {
                // Outside the list, so the chips slide to the screen's edges.
                if !model.board.sections.isEmpty {
                    TabFilterChips(model: model)
                }
            }
            .animation(.smooth(duration: 0.4), value: groups.map(\.id))
            .animation(.snappy(duration: 0.3), value: expanded)
            .animation(.smooth(duration: 0.3), value: model.visibleRows.map(\.id))
            .overlay { emptyState }
            .refreshable {
                refreshes += 1
                await model.reload()
            }
            .photosStyleHeader(title: "Open now", subtitle: subtitle)
            .openTabsNotice(model)
            .sensoryFeedback(.selection, trigger: model.groupBy)
            .sensoryFeedback(.selection, trigger: model.filter)
            .sensoryFeedback(.selection, trigger: expanded)
            .sensoryFeedback(.impact(weight: .light), trigger: refreshes)
            .sensoryFeedback(.success, trigger: model.succeededActions)
            .sensoryFeedback(.error, trigger: model.failedActions)
            .sensoryFeedback(trigger: model.feedback) { _, feedback in
                switch feedback?.kind {
                case .success:
                    .success
                case .selection:
                    .selection
                case nil:
                    nil
                }
            }
            .task {
                if !model.board.isLoaded {
                    await model.reload()
                }
            }
        }
    }

    /// A long group shows this many tabs until "Show more".
    private static let collapsedRowCount = 3
    /// A group with fewer tabs than this hidden is shown whole: "Show 1 more" is not worth a row.
    private static let minimumHiddenToCollapse = 2

    private func section(_ group: TabGroup) -> some View {
        let isOpen = expanded.contains(group.id)
        let hidden = group.count - Self.collapsedRowCount
        let collapses = hidden >= Self.minimumHiddenToCollapse
        let shown = collapses && !isOpen
            ? Array(group.rows.prefix(Self.collapsedRowCount))
            : group.rows
        return Section {
            ForEach(shown) { row in
                TabListRow(
                    row: row,
                    model: model,
                    deviceName: showsDevice ? deviceName(of: row) : nil
                )
            }
            if collapses {
                TabGroupMoreRow(group: group, hiddenCount: hidden, isExpanded: isOpen) {
                    toggle(group.id)
                }
            }
        } header: {
            TabGroupHeader(group: group, model: model)
        }
        .headerProminence(.increased)
    }

    private func toggle(_ id: String) {
        if expanded.contains(id) {
            expanded.remove(id)
        } else {
            expanded.insert(id)
        }
    }

    private var showsDevice: Bool {
        model.groupBy == .topic && model.board.sections.count > 1
    }

    private func deviceName(of row: TabRow) -> String? {
        model.board.sections.first { $0.device.id == row.deviceID }?.device.name
    }

    /// How many tabs are open, on how many devices, in how many groups, once the board has loaded.
    private var subtitle: String? {
        let sections = model.board.sections
        guard !sections.isEmpty else {
            return nil
        }
        let tabs = sections.reduce(0) { $0 + $1.rows.count }
        let tabsText = tabs == 1 ? "1 tab" : "\(tabs) tabs"
        let devicesText = sections.count == 1 ? "1 device" : "\(sections.count) devices"
        guard model.groupBy == .topic else {
            return "\(tabsText) on \(devicesText)"
        }
        let groups = model.totalGroupCount
        let groupsText = groups == 1 ? "1 group" : "\(groups) groups"
        return "\(tabsText) on \(devicesText) · \(groupsText)"
    }

    @ViewBuilder private var emptyState: some View {
        if model.board.sections.isEmpty {
            if let failure = model.failure {
                ContentUnavailableView {
                    Label("Can't load tabs", systemImage: "wifi.exclamationmark")
                } description: {
                    Text(failure.message)
                } actions: {
                    Button("Try again") {
                        Task { await model.reload() }
                    }
                    .buttonStyle(.bordered)
                }
            } else if model.board.isLoaded {
                ContentUnavailableView(
                    "No open tabs",
                    systemImage: "macbook.and.iphone",
                    description: Text("Tabs open in Zen with the SeeLater extension, or in Safari "
                        + "on a Mac with the SeeLater agent, show up here.")
                )
            } else {
                ProgressView()
            }
        }
    }
}

#Preview("Open now") {
    OpenTabsView(
        model: OpenTabsModel(
            service: SampleOpenTabsService(),
            grouping: SampleTabs.groupingModel()
        )
    )
}
