import StashAPI
import StashUI
import SwiftUI

/// The quick filters over the list: every device or one, and tabs untouched for two weeks. Glass
/// chips in one container so they blend as they move. The row spans the whole screen and the
/// chips rest on the content margin, so they slide to the screen's edges, never clipped.
struct TabFilterChips: View {
    /// Where the first chip rests and the last one stops, as the list's own text does.
    private static var contentMargin: CGFloat { 20 }
    /// The chosen chip's fill: the text colour, faint, so it reads as pressed in, not loud.
    private static var selectedFill: Double { 0.16 }

    let model: OpenTabsModel

    var body: some View {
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
            }
        }
        .contentMargins(.horizontal, Self.contentMargin, for: .scrollContent)
        .scrollIndicators(.hidden)
        .padding(.bottom, 8)
        .accessibilityIdentifier("tab-filters")
    }

    private var devices: [TabSection] {
        model.board.sections
    }

    private func chip(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(isOn ? .semibold : .medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .foregroundStyle(isOn ? Color.primary : Color.secondary)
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

/// Closes every tab the "Older than 2 weeks" filter shows.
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
