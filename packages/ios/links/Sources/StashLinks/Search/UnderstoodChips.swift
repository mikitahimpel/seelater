import SwiftUI

/// How the on-device model read the phrase: one Liquid Glass chip for each part, and a tap on a
/// chip takes that part off the search.
struct UnderstoodChips: View {
    let chips: [UnderstoodSearch.Chip]
    let remove: (UnderstoodSearch.Part) -> Void

    var body: some View {
        GlassEffectContainer(spacing: 8) {
            ChipFlow(spacing: 8) {
                ForEach(chips) { chip in
                    Button {
                        remove(chip.part)
                    } label: {
                        HStack(spacing: 6) {
                            Text(chip.title)
                                .font(.subheadline.weight(.medium))
                                .lineLimit(1)
                            Image(systemName: "xmark")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.secondary)
                                .accessibilityHidden(true)
                        }
                    }
                    .buttonStyle(.glass)
                    .tint(.primary)
                    .accessibilityLabel("Remove \(chip.title)")
                    .accessibilityIdentifier("understood-chip-\(chip.title)")
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
                }
            }
        }
        .animation(.spring(duration: 0.3, bounce: 0), value: chips)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("understood-chips")
    }
}
