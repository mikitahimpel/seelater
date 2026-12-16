import CoreGraphics

public struct TabBarMetrics: Equatable, Sendable {
    public static let regularHeight: CGFloat = 62
    public static let compactHeight: CGFloat = 50
    public static let sideInset: CGFloat = 21
    public static let bottomGapOnHomeIndicator: CGFloat = 21
    public static let bottomGapWithoutHomeIndicator: CGFloat = 8
    public static let capsuleToCircle: CGFloat = 8
    public static let highlightInset: CGFloat = 4
    public static let landscapeInset: CGFloat = 8

    public let height: CGFloat
    public let isCompactHeight: Bool
    public let bottomSafeInset: CGFloat

    public init(isCompactHeight: Bool, bottomSafeInset: CGFloat) {
        self.isCompactHeight = isCompactHeight
        self.bottomSafeInset = bottomSafeInset
        self.height = isCompactHeight ? Self.compactHeight : Self.regularHeight
    }

    public var bottomGap: CGFloat {
        if isCompactHeight || bottomSafeInset == 0 {
            return Self.bottomGapWithoutHomeIndicator
        }
        return Self.bottomGapOnHomeIndicator
    }

    public var bottomPadding: CGFloat {
        bottomGap - bottomSafeInset
    }

    public var sideMargin: CGFloat {
        isCompactHeight ? Self.landscapeInset : Self.sideInset
    }
}
