import SeeLaterUI
import SwiftUI

struct TabsPlaceholder: View {
    private static let sectionCount = 2
    private static let rowCount = 3
    private static let iconSide: CGFloat = 28
    private static let iconCorner: CGFloat = 0.22

    var body: some View {
        ForEach(0..<Self.sectionCount, id: \.self) { section in
            Section {
                ForEach(0..<Self.rowCount, id: \.self) { row in
                    self.row(section * Self.rowCount + row)
                }
            } header: {
                SkeletonLine(.rowTitle, width: section == 0 ? 0.34 : 0.26)
                    .padding(.vertical, 2)
                    .skeleton()
            }
            .headerProminence(.increased)
        }
    }

    private func row(_ index: Int) -> some View {
        HStack(spacing: 12) {
            SkeletonTile(radius: Self.iconSide * Self.iconCorner)
                .frame(width: Self.iconSide, height: Self.iconSide)
            VStack(alignment: .leading, spacing: 2) {
                SkeletonLine(.body, width: SkeletonWidths.title(index))
                SkeletonLine(.meta, width: SkeletonWidths.meta(index))
            }
        }
        .skeleton()
    }
}

struct TabFilterChipsSkeleton: View {
    private static let chipHeight: CGFloat = 36
    private static let widths: [CGFloat] = [152, 176]

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Self.widths, id: \.self) { width in
                Capsule()
                    .fill(SkeletonMetrics.fill)
                    .frame(width: width, height: Self.chipHeight)
            }
            Spacer(minLength: 0)
        }
        .skeleton()
    }
}
