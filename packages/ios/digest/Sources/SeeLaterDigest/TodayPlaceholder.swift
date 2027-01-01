import SeeLaterUI
import SwiftUI

struct TodayPlaceholder: View {
    private static let rowCount = 4
    private static let sideMargin: CGFloat = 20
    private static let heroAspect = CoverFrame.heroPictureAspect
    private static let coverSide: CGFloat = 76

    var body: some View {
        lead
            .listRowInsets(insets(top: 8, bottom: 20))
            .listRowSeparator(.hidden)
        ForEach(1...Self.rowCount, id: \.self) { index in
            row(index)
                .listRowInsets(insets(top: 10, bottom: 10))
                .listRowSeparator(.hidden)
        }
    }

    private var lead: some View {
        VStack(alignment: .leading, spacing: 12) {
            SkeletonCover(.hero)
                .aspectRatio(Self.heroAspect, contentMode: .fit)
                .frame(maxWidth: .infinity)
            VStack(alignment: .leading, spacing: 6) {
                SkeletonLine(.meta, width: SkeletonWidths.meta(0))
                VStack(alignment: .leading, spacing: 0) {
                    SkeletonLine(.cardTitle, width: SkeletonWidths.title(0))
                    SkeletonLine(.cardTitle, width: SkeletonWidths.second(0))
                }
                VStack(alignment: .leading, spacing: 0) {
                    SkeletonLine(.body, width: SkeletonWidths.summary(0))
                    SkeletonLine(.body, width: SkeletonWidths.summary(1))
                    SkeletonLine(.body, width: SkeletonWidths.second(2))
                }
            }
            .frame(maxWidth: ReadingMeasure.maxWidth, alignment: .leading)
            .padding(.horizontal, 4)
        }
        .skeleton()
    }

    private func row(_ index: Int) -> some View {
        HStack(alignment: .top, spacing: 14) {
            SkeletonCover(.thumbnail)
                .frame(width: Self.coverSide, height: Self.coverSide)
            VStack(alignment: .leading, spacing: 4) {
                VStack(alignment: .leading, spacing: 0) {
                    SkeletonLine(.rowTitle, width: SkeletonWidths.title(index))
                    SkeletonLine(.rowTitle, width: SkeletonWidths.second(index))
                }
                SkeletonLine(.meta, width: SkeletonWidths.meta(index))
                    .padding(.top, 2)
            }
            .frame(maxWidth: ReadingMeasure.maxWidth, alignment: .leading)
        }
        .skeleton()
    }

    private func insets(top: CGFloat, bottom: CGFloat) -> EdgeInsets {
        EdgeInsets(top: top, leading: Self.sideMargin, bottom: bottom, trailing: Self.sideMargin)
    }
}
