import StashAPI
import StashUI
import SwiftUI

/// The heading of a group's section: its name, how many tabs, and a menu for the whole group.
struct TabGroupHeader: View {
    let group: TabGroup
    let model: OpenTabsModel

    var body: some View {
        HStack(spacing: 10) {
            Text(group.name)
                .font(.headline)
                .foregroundStyle(.primary)
                .lineLimit(1)
            Text("\(group.count)")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
                .accessibilityLabel(group.count == 1 ? "1 tab" : "\(group.count) tabs")
            Spacer(minLength: 0)
            menu
        }
        .textCase(nil)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isHeader)
    }

    private var menu: some View {
        Menu {
            Button {
                Task { await model.closeAll(group.rows) }
            } label: {
                Label("Close all", systemImage: "xmark")
            }
            .disabled(group.closableRows.isEmpty)
            Button {
                Task { await model.saveAll(group.rows) }
            } label: {
                Label("Save all to Inbox", systemImage: "tray.and.arrow.down")
            }
            .disabled(group.unsavedRows.isEmpty)
        } label: {
            Image(systemName: "ellipsis")
                .font(.footnote.weight(.semibold))
                .frame(width: 24, height: 24)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.circle)
        .controlSize(.small)
        .tint(.primary)
        .accessibilityLabel("Actions for \(group.name)")
        .accessibilityIdentifier("group-menu-\(group.id)")
    }
}

/// The row that opens a long group in place, and the one that folds it back.
struct TabGroupMoreRow: View {
    let group: TabGroup
    let hiddenCount: Int
    let isExpanded: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 8) {
                Text(isExpanded ? "Show fewer" : "Show \(hiddenCount) more")
                    .font(.subheadline.weight(.medium))
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    .accessibilityHidden(true)
                Spacer(minLength: 0)
            }
            .foregroundStyle(.secondary)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("more-\(group.id)")
    }
}
