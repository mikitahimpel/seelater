import StashAPI
import StashUI
import SwiftUI

/// The quick filters over the list: every device or one, and tabs untouched for two weeks. Glass
/// chips in one container so they blend as they move; the chosen one is the prominent one.
struct TabFilterChips: View {
    let model: OpenTabsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal) {
                GlassEffectContainer(spacing: 8) {
                    HStack(spacing: 8) {
                        chip("All devices", isOn: model.filter.deviceID == nil) {
                            model.filter.deviceID = nil
                        }
                        if devices.count > 1 {
                            ForEach(devices) { section in
                                chip(
                                    section.device.name,
                                    isOn: model.filter.deviceID == section.device.id
                                ) {
                                    model.filter.deviceID = section.device.id
                                }
                            }
                        }
                        chip("Older than 2 weeks", isOn: model.filter.olderThanTwoWeeks) {
                            model.filter.olderThanTwoWeeks.toggle()
                        }
                    }
                    .padding(.horizontal, 20)
                }
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -20)
            if model.filter.olderThanTwoWeeks, !model.visibleRows.isEmpty {
                closeOldButton
            }
        }
        .accessibilityIdentifier("tab-filters")
    }

    private var devices: [TabSection] {
        model.board.sections
    }

    private var closeOldButton: some View {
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

    private func chip(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .foregroundStyle(isOn ? Color.white : Color.primary)
                .glassEffect(
                    isOn ? .regular.tint(.copper).interactive() : .regular.interactive(),
                    in: .capsule
                )
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
