import SeeLaterAPI
import SeeLaterUI
import SwiftUI

struct TabFilterChips: View {
    private static var contentMargin: CGFloat { 20 }
    private static var selectedFill: Double { 0.16 }

    let model: OpenTabsModel

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                groupByMenu
                chip("Older than 2 weeks", isOn: model.filter.olderThanTwoWeeks) {
                    model.filter.olderThanTwoWeeks.toggle()
                }
            }
        }
        .contentMargins(.horizontal, Self.contentMargin, for: .scrollContent)
        .scrollIndicators(.hidden)
        .padding(.bottom, 8)
        .accessibilityIdentifier("tab-filters")
    }

    private var groupByMenu: some View {
        @Bindable var model = model
        return Menu {
            Picker("Group by", selection: $model.groupBy) {
                ForEach(TabGroupBy.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text("Group by: \(model.groupBy.title)")
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .foregroundStyle(Color.primary)
            .glassEffect(.regular.interactive(), in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("group-by-menu")
    }

    private func chip(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(isOn ? .semibold : .medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .foregroundStyle(Color.primary)
                .glassEffect(
                    isOn
                        ? .regular.tint(Color.primary.opacity(Self.selectedFill)).interactive()
                        : .regular.interactive(),
                    in: .capsule
                )
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

struct CloseOldButton: View {
    let model: OpenTabsModel

    var body: some View {
        Button {
            Task { await model.closeAll(model.visibleRows) }
        } label: {
            Label("Close all old (\(model.visibleRows.count))", systemImage: "xmark")
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .controlSize(.small)
        .tint(.primary)
        .accessibilityIdentifier("close-all-old")
    }
}
