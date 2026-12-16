import SwiftUI

public enum CoverKind: Sendable, Equatable, CaseIterable {
    case photo
    case card
    case logo

    static let logoSquareLimit = 256
    static let squareTolerance = 0.1
    static let smallContentShare = 0.45

    static func classify(
        hasFlatEdge: Bool, pixelWidth: Int, pixelHeight: Int, contentExtent: CGSize
    ) -> CoverKind {
        guard hasFlatEdge else {
            return .photo
        }
        let aspect = Double(pixelWidth) / Double(max(pixelHeight, 1))
        let isSquare = abs(aspect - 1) <= squareTolerance
        let isSmallSquare = isSquare && max(pixelWidth, pixelHeight) <= logoSquareLimit
        let isSmallMark = contentExtent.width <= smallContentShare
            && contentExtent.height <= smallContentShare
        return isSmallSquare || isSmallMark ? .logo : .card
    }
}

public enum CoverFrame: Sendable, Equatable, CaseIterable {
    case thumbnail
    case card
    case hero

    static let thumbnailCornerShare: CGFloat = 0.22
    static let cardCornerRadius: CGFloat = 18
    static let heroCornerRadius: CGFloat = 28

    func cornerRadius(side: CGFloat) -> CGFloat {
        switch self {
        case .thumbnail: side * Self.thumbnailCornerShare
        case .card: Self.cardCornerRadius
        case .hero: Self.heroCornerRadius
        }
    }

    public static let heroWellAspect: CGFloat = 2
    static let heroAspectRange: ClosedRange<CGFloat> = 1...2
}

public struct CoverLayout: Equatable, Sendable {
    public enum Treatment: Equatable, Sendable {
        case fill
        case fit(inset: CGFloat)
        case centred(share: CGFloat)
        case siteIcon(share: CGFloat)
        case well
    }

    public let treatment: Treatment
    public let frameAspect: CGFloat?

    static let logoShare: [CoverFrame: CGFloat] = [.thumbnail: 0.6, .card: 0.4, .hero: 0.3]
    static let cardInset: [CoverFrame: CGFloat] = [.thumbnail: 0, .card: 0.06, .hero: 0.06]
    static let siteIconShare: CGFloat = 0.55

    public static func layout(
        kind: CoverKind?, pictureAspect: CGFloat, frame: CoverFrame
    ) -> CoverLayout {
        let heroAspect = frame == .hero ? heroAspect(for: kind, pictureAspect: pictureAspect) : nil
        guard let kind else {
            return CoverLayout(treatment: .well, frameAspect: heroAspect)
        }
        switch kind {
        case .photo:
            return CoverLayout(treatment: .fill, frameAspect: heroAspect)
        case .card:
            let treatment: Treatment = frame == .thumbnail
                ? .siteIcon(share: siteIconShare)
                : .fit(inset: cardInset[frame] ?? 0)
            return CoverLayout(treatment: treatment, frameAspect: heroAspect)
        case .logo:
            return CoverLayout(
                treatment: .centred(share: logoShare[frame] ?? 0.5), frameAspect: heroAspect
            )
        }
    }

    private static func heroAspect(for kind: CoverKind?, pictureAspect: CGFloat) -> CGFloat {
        guard let kind, kind != .logo else {
            return CoverFrame.heroWellAspect
        }
        let range = CoverFrame.heroAspectRange
        return min(max(pictureAspect, range.lowerBound), range.upperBound)
    }
}

enum CoverFit {
    static let minimumInset: CGFloat = 10

    static func room(in frame: CGSize, inset: CGFloat) -> CGSize {
        let margin = max(min(frame.width, frame.height) * inset, minimumInset)
        return CGSize(
            width: max(frame.width - 2 * margin, 0), height: max(frame.height - 2 * margin, 0)
        )
    }
}

enum CoverCrop {
    static func origin(pictureAspect: CGFloat, frame: CGSize, focus: CGPoint) -> CGPoint {
        let size = coveredSize(pictureAspect: pictureAspect, frame: frame)
        return CGPoint(
            x: clamp(frame.width / 2 - focus.x * size.width, size.width - frame.width),
            y: clamp(frame.height / 2 - focus.y * size.height, size.height - frame.height)
        )
    }

    static func coveredSize(pictureAspect: CGFloat, frame: CGSize) -> CGSize {
        guard frame.width > 0, frame.height > 0, pictureAspect > 0 else {
            return frame
        }
        if pictureAspect > frame.width / frame.height {
            return CGSize(width: frame.height * pictureAspect, height: frame.height)
        }
        return CGSize(width: frame.width, height: frame.width / pictureAspect)
    }

    private static func clamp(_ value: CGFloat, _ overflow: CGFloat) -> CGFloat {
        min(0, max(-overflow, value))
    }
}

public struct CoverShape: InsettableShape {
    let frame: CoverFrame
    var insetAmount: CGFloat = 0

    public init(_ frame: CoverFrame) {
        self.frame = frame
    }

    public func path(in rect: CGRect) -> Path {
        let inner = rect.insetBy(dx: insetAmount, dy: insetAmount)
        let radius = frame.cornerRadius(side: min(inner.width, inner.height))
        return RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: inner)
    }

    public func inset(by amount: CGFloat) -> CoverShape {
        var shape = self
        shape.insetAmount += amount
        return shape
    }
}
