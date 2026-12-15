import StashAPI
import StashUI
import SwiftUI

/// Open now: the tabs open on every device, grouped by topic (named by the on-device model) or,
/// without it, by site. Tap a group to open it; Close all and Save all act on the whole group,
/// with Undo. Tap a tab to open it here; swipe it for Done or Save.
public struct OpenTabsView: View {
    let model: OpenTabsModel

    @State private var expanded: Set<String> = []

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
                if !model.board.sections.isEmpty {
                    TabFilterChips(model: model)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                }
                ForEach(groups) { group in
                    section(group)
                }
                if groups.isEmpty, model.filter.isActive, !model.board.sections.isEmpty {
                    ContentUnavailableView(
                        "No tabs match",
                        systemImage: "line.3.horizontal.decrease",
                        description: Text("Change the filter to see the other tabs.")
                    )
                    .listRowBackground(Color.clear)
                }
            }
            #if os(iOS)
            .listStyle(.insetGrouped)
            .listSectionSpacing(10)
            #endif
            .animation(.smooth(duration: 0.4), value: groups.map(\.id))
            .animation(.snappy(duration: 0.3), value: expanded)
            .animation(.smooth(duration: 0.3), value: model.visibleRows.map(\.id))
            .overlay { emptyState }
            .refreshable { await model.reload() }
            .photosStyleHeader(title: "Open now", subtitle: subtitle)
            .openTabsNotice(model)
            .sensoryFeedback(.success, trigger: model.succeededActions)
            .sensoryFeedback(.error, trigger: model.failedActions)
            .sensoryFeedback(trigger: model.feedback) { _, feedback in
                switch feedback?.kind {
                case .warning:
                    .impact(weight: .medium)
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

    private func section(_ group: TabGroup) -> some View {
        let isOpen = expanded.contains(group.id)
        return Section {
            TabGroupCard(
                group: group,
                deviceNames: group.deviceNames(in: model.board.sections),
                isExpanded: isOpen,
                model: model
            ) {
                toggle(group.id)
            }
            if isOpen {
                TabGroupActions(group: group, model: model)
                    .listRowSeparator(.hidden)
                    .transition(.opacity)
                ForEach(group.rows) { row in
                    TabListRow(
                        row: row,
                        model: model,
                        deviceName: showsDevice ? deviceName(of: row) : nil
                    )
                }
            }
        }
    }

    private func toggle(_ id: String) {
        if expanded.contains(id) {
            expanded.remove(id)
        } else {
            expanded.insert(id)
        }
    }

    private var showsDevice: Bool {
        model.board.sections.count > 1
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
