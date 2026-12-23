import SeeLaterUI
import SwiftUI

struct LinkRowSkeleton: View {
    private static let thumbnailSide: CGFloat = 56

    let index: Int

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        layout {
            SkeletonCover(.thumbnail)
                .frame(width: Self.thumbnailSide, height: Self.thumbnailSide)
            VStack(alignment: .leading, spacing: 4) {
                SkeletonLine(.rowTitle, width: SkeletonWidths.title(index))
                if index % 2 == 0 {
                    SkeletonLine(.rowTitle, width: SkeletonWidths.second(index))
                }
                SkeletonLine(.summary, width: SkeletonWidths.summary(index))
                if index % 2 == 1 {
                    SkeletonLine(.summary, width: SkeletonWidths.second(index + 2))
                }
                SkeletonLine(.meta, width: SkeletonWidths.meta(index))
            }
        }
        .padding(.vertical, 4)
        .skeleton()
    }
}

struct LinkRowsPlaceholder: View {
    static let rowCount = 8

    var body: some View {
        ForEach(0..<Self.rowCount, id: \.self) { index in
            LinkRowSkeleton(index: index)
        }
    }
}

struct LinkCardSkeleton: View {
    let index: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SkeletonCover(.card)
                .frame(width: LinkCard.width, height: LinkCard.coverHeight)
            VStack(alignment: .leading, spacing: 0) {
                SkeletonLine(.compactTitle, width: SkeletonWidths.title(index))
                SkeletonLine(.compactTitle, width: SkeletonWidths.second(index))
            }
            SkeletonLine(.meta, width: SkeletonWidths.meta(index))
        }
        .frame(width: LinkCard.width, alignment: .leading)
    }
}

struct LinkCardsPlaceholder: View {
    private static let cardCount = 4

    let margin: CGFloat

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: 14) {
                ForEach(0..<Self.cardCount, id: \.self) { index in
                    LinkCardSkeleton(index: index)
                }
            }
        }
        .contentMargins(.horizontal, margin, for: .scrollContent)
        .scrollIndicators(.hidden)
        .scrollDisabled(true)
        .skeleton()
    }
}
