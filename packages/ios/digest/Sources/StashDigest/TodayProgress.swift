import StashUI
import SwiftUI

/// "1 of 3 read" over a thin line that fills with copper as the day's picks are read.
struct TodayProgress: View {
    /// The line's height, in points: a hairline with enough body to show its fill.
    private static var lineHeight: CGFloat { 4 }

    let today: Today

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(today.progressLine ?? "")
                .textStyle(.sectionHeader)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .contentTransition(.numericText(value: Double(today.finished)))
            Capsule()
                .fill(.quaternary)
                .frame(height: Self.lineHeight)
                .overlay(alignment: .leading) {
                    GeometryReader { proxy in
                        Capsule()
                            .fill(Color.copper)
                            .frame(width: proxy.size.width * today.progress)
                    }
                }
        }
        .animation(.spring(duration: 0.5, bounce: 0), value: today.progress)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("today-progress")
    }
}
