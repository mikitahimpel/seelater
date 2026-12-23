import SeeLaterUI
import SwiftUI
import WidgetKit

struct NextToReadSkeleton: View {
    private static let smallCoverHeight: CGFloat = 48
    private static let rowCoverSide: CGFloat = 38
    private static let rows = 3

    let family: WidgetFamily

    var body: some View {
        switch family {
        case .accessoryInline:
            SkeletonLine(.body, width: 0.8)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                SkeletonLine(.fine, width: 0.4)
                SkeletonLine(.action, width: 0.9)
                SkeletonLine(.action, width: 0.6)
            }
        case .systemMedium:
            medium
        default:
            small
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            SkeletonTile(radius: 12)
                .frame(maxWidth: .infinity)
                .frame(height: Self.smallCoverHeight)
            VStack(alignment: .leading, spacing: 0) {
                SkeletonLine(.compactTitle, width: 0.9)
                SkeletonLine(.compactTitle, width: 0.7)
                SkeletonLine(.compactTitle, width: 0.4)
            }
            Spacer(minLength: 0)
            SkeletonLine(.meta, width: 0.5)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var medium: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(0..<Self.rows, id: \.self) { index in
                if index > 0 {
                    Spacer(minLength: 6)
                }
                HStack(spacing: 12) {
                    SkeletonTile(radius: 9)
                        .frame(width: Self.rowCoverSide, height: Self.rowCoverSide)
                    VStack(alignment: .leading, spacing: 1) {
                        SkeletonLine(.compactTitle, width: SkeletonWidths.title(index))
                        SkeletonLine(.meta, width: SkeletonWidths.meta(index))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
