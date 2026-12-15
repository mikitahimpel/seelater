import StashAPI
import StashUI
import SwiftUI

/// A group as the first row of its section: the stacked site icons, the name, how many tabs on
/// which devices. Tap to open or close it; swipe or touch and hold for Close all and Save all.
struct TabGroupCard: View {
    let group: TabGroup
    let deviceNames: [String]
    let isExpanded: Bool
    let model: OpenTabsModel
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 14) {
                SiteIconStack(rows: group.siteRepresentatives)
                VStack(alignment: .leading, spacing: 2) {
                    Text(group.name)
                        .stashText(.rowTitle)
                        .lineLimit(2)
                    Text(detail)
                        .stashText(.meta, tone: .secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .tint(.primary)
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            closeButton.tint(.gray)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            saveButton.tint(.gray)
        }
        .contextMenu {
            closeButton
            saveButton
        }
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
        .accessibilityHint("Shows the tabs in this group")
        .accessibilityIdentifier("group-\(group.id)")
    }

    private var detail: String {
        let tabs = group.count == 1 ? "1 tab" : "\(group.count) tabs"
        return ([tabs] + deviceNames).joined(separator: " · ")
    }

    var closeButton: some View {
        Button {
            Task { await model.closeAll(group.rows) }
        } label: {
            Label("Close all", systemImage: "xmark")
        }
        .disabled(group.closableRows.isEmpty)
    }

    var saveButton: some View {
        Button {
            Task { await model.saveAll(group.rows) }
        } label: {
            Label("Save all to Inbox", systemImage: "tray.and.arrow.down")
        }
        .disabled(group.unsavedRows.isEmpty)
    }
}

/// The two actions on a whole group, under its card while it is open.
struct TabGroupActions: View {
    let group: TabGroup
    let model: OpenTabsModel

    var body: some View {
        HStack(spacing: 10) {
            Button {
                Task { await model.closeAll(group.rows) }
            } label: {
                Label("Close all", systemImage: "xmark")
            }
            .disabled(group.closableRows.isEmpty)
            .accessibilityIdentifier("close-all-\(group.id)")
            Button {
                Task { await model.saveAll(group.rows) }
            } label: {
                Label("Save all to Inbox", systemImage: "tray.and.arrow.down")
            }
            .disabled(group.unsavedRows.isEmpty)
            .accessibilityIdentifier("save-all-\(group.id)")
            Spacer(minLength: 0)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .controlSize(.small)
        .tint(.primary)
        .font(.footnote.weight(.medium))
    }
}
