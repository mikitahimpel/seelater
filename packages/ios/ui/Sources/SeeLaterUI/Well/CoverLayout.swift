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

    /// The hero never waits for its picture to take a shape: a link that names a picture reserves
    /// 3:2 before it loads, so the page's text does not move when the picture arrives. A picture of another shape fills or sits whole inside (`CoverCrop`).
    public static let heroPictureAspect: CGFloat = 3 / 2
    /// A link that names no picture shows the well, which is known before anything loads.
    public static let heroWellAspect: CGFloat = 2
    /// A video's picture is a frame of the video, designed to be seen whole (a face, a title at
    /// its edges), so a video link that names a picture is video-shaped in every frame.
    public static let videoAspect: CGFloat = 16 / 9

    /// The frame's own aspect, or nil where the place sizes it (a thumbnail, a card).
    public func aspect(namesPicture: Bool, isVideo: Bool = false) -> CGFloat? {
        if isVideo, namesPicture {
            return Self.videoAspect
        }
        guard self == .hero else {
            return nil
        }
        return namesPicture ? Self.heroPictureAspect : Self.heroWellAspect
    }
}

public struct CoverLayout: Equatable, Sendable {
    public enum Treatment: Equatable, Sendable {
        case fill
        case fit(inset: CGFloat)
        case centred(share: CGFloat)
        case siteIcon(share: CGFloat)
        case well
        /// `CoverPicture.videoFrame` filled around its centre: a 16:9 frame in a video-shaped
        /// frame loses nothing.
        case videoFrame
    }

    public let treatment: Treatment

    static let logoShare: [CoverFrame: CGFloat] = [.thumbnail: 0.6, .card: 0.4, .hero: 0.3]
    static let cardInset: [CoverFrame: CGFloat] = [.thumbnail: 0.06, .card: 0.06, .hero: 0.06]
    static let siteIconShare: CGFloat = 0.55

    /// `videoFrame`: a video link whose picture is a landscape frame (`CoverPicture.isVideoFrame`).
    /// Any other picture of a video link takes its kind's row.
    public static func layout(
        kind: CoverKind?, frame: CoverFrame, videoFrame: Bool = false
    ) -> CoverLayout {
        if kind != nil, videoFrame {
            return CoverLayout(treatment: .videoFrame)
        }
        guard let kind else {
            return CoverLayout(treatment: frame == .hero ? .well : .siteIcon(share: siteIconShare))
        }
        switch kind {
        case .photo:
            return CoverLayout(treatment: .fill)
        case .card:
            return CoverLayout(treatment: .fit(inset: cardInset[frame] ?? 0))
        case .logo:
            return CoverLayout(treatment: .centred(share: logoShare[frame] ?? 0.5))
        }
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
