import StashAPI
import StashUI
import SwiftUI

/// Open now: the tabs open on every device, one section per device. Tap a tab to open it here;
/// swipe it for Done (saved as done, and closed on its device when Stash may) or Save.
public struct OpenTabsView: View {
    let model: OpenTabsModel

    public init(model: OpenTabsModel) {
        self.model = model
    }

    public var body: some View {
        NavigationStack {
            List {
                if let failure = model.failure, !model.board.sections.isEmpty {
                    Label(failure.message, systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .listRowSeparator(.hidden)
                }
                ForEach(model.board.sections) { section in
                    Section {
                        ForEach(section.rows) { row in
                            TabListRow(row: row, model: model)
                        }
                    } header: {
                        DeviceHeader(section: section)
                    }
                }
            }
            #if os(iOS)
            .listStyle(.insetGrouped)
            #endif
            .animation(.default, value: model.board.sections.flatMap { $0.rows.map(\.id) })
            .overlay { emptyState }
            .refreshable { await model.reload() }
            .photosStyleHeader(title: "Open now", subtitle: subtitle)
            .sensoryFeedback(.success, trigger: model.succeededActions)
            .sensoryFeedback(.error, trigger: model.failedActions)
            .task {
                if !model.board.isLoaded {
                    await model.reload()
                }
            }
        }
    }

    /// How many tabs are open and on how many devices, once the board has loaded.
    private var subtitle: String? {
        let sections = model.board.sections
        guard !sections.isEmpty else {
            return nil
        }
        let tabs = sections.reduce(0) { $0 + $1.rows.count }
        let tabsText = tabs == 1 ? "1 tab" : "\(tabs) tabs"
        let devicesText = sections.count == 1 ? "1 device" : "\(sections.count) devices"
        return "\(tabsText) on \(devicesText)"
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

/// A device's name, what it is, and whether it still reports.
struct DeviceHeader: View {
    let section: TabSection

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: Self.symbol(section.device.kind))
                .accessibilityHidden(true)
            Text(section.device.name)
            Spacer(minLength: 8)
            if section.silent {
                silentNote
            } else {
                Text(section.rows.count, format: .number)
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(section.rows.count)))
                    .animation(.spring(duration: 0.3, bounce: 0), value: section.rows.count)
                    .accessibilityLabel("\(section.rows.count) tabs")
            }
        }
    }

    @ViewBuilder private var silentNote: some View {
        if let lastSeenAt = section.lastSeenAt {
            Text("Last seen \(lastSeenAt, format: .relative(presentation: .named))")
        } else {
            Text("Not reporting")
        }
    }

    static func symbol(_ kind: DeviceKind) -> String {
        switch kind {
        case .zen:
            "globe"
        case .ios:
            "iphone"
        case .macAgent:
            "laptopcomputer"
        }
    }
}

#Preview("Open now") {
    OpenTabsView(model: OpenTabsModel(service: SampleOpenTabsService()))
}
