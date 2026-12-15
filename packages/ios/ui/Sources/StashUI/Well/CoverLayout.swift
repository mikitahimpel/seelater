import SwiftUI

/// What a link's picture is, decided once when it loads. It decides how the picture is shown in
/// every frame (`CoverLayout`).
public enum CoverKind: Sendable, Equatable, CaseIterable {
    /// Varied edges: a photo or a video frame (after cutting letterbox bars).
    case photo
    /// A flat-coloured edge with text or graphics inside: a GitHub, X or docs preview card.
    case card
    /// A flat-coloured edge with a small mark in it, or a flat-edged square of 256 px or less: a
    /// logo, an app icon, an avatar.
    case logo

    /// The side in pixels up to which a flat-edged square is a logo, whatever fills it.
    static let logoSquareLimit = 256
    /// How far from 1:1 a picture may be and still be a square.
    static let squareTolerance = 0.1
    /// A mark whose width and height are both within this share of the picture is small.
    static let smallContentShare = 0.45

    /// The kind of a decoded picture.
    /// - Parameters:
    ///   - hasFlatEdge: whether the picture's edge is one flat colour (`FlatEdge`).
    ///   - contentExtent: the width and height, as shares of the picture, of what differs from
    ///     that edge colour (`ContentExtent`).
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

/// The three frames a picture appears in. Every place that shows a link's picture names one.
public enum CoverFrame: Sendable, Equatable, CaseIterable {
    /// A small square: the rows of the Inbox, Search and Today (about 56–72 pt).
    case thumbnail
    /// A medium landscape card, about 4:3: More like this, Search's Recently saved.
    case card
    /// Large: a link's page and Today's first pick. Its shape follows the picture.
    case hero

    /// Corner radius of a thumbnail as a share of its side, close to an app icon's.
    static let thumbnailCornerShare: CGFloat = 0.22
    static let cardCornerRadius: CGFloat = 18
    static let heroCornerRadius: CGFloat = 28

    /// The corner radius for a frame of this size.
    func cornerRadius(side: CGFloat) -> CGFloat {
        switch self {
        case .thumbnail: side * Self.thumbnailCornerShare
        case .card: Self.cardCornerRadius
        case .hero: Self.heroCornerRadius
        }
    }

    /// The hero's width over its height before a picture decides it, and for a logo.
    public static let heroWellAspect: CGFloat = 2
    /// The hero follows a picture's own aspect between these, so a tall picture is not a tower
    /// and a wide one is not a strip.
    static let heroAspectRange: ClosedRange<CGFloat> = 1...2
}

/// How a picture of one kind is drawn in one frame. The rule table, in one place:
///
/// | | thumbnail | card | hero |
/// |---|---|---|---|
/// | photo | fill, around the subject | fill, around the subject | frame takes the aspect, fill |
/// | card | the site's icon on the card's edge colour | trimmed, whole, 6% inset | trimmed, whole, 6% inset |
/// | logo | 60% on its edge colour | 40% | 30%, frame 2:1 |
/// | none | the well | the well | the well |
public struct CoverLayout: Equatable, Sendable {
    public enum Treatment: Equatable, Sendable {
        /// Scaled to cover the frame and cropped, anchored so the picture's subject stays in.
        case fill
        /// Scaled to fit whole, on the picture's edge colour, with `inset` as a share of the
        /// frame's shorter side kept clear all round.
        case fit(inset: CGFloat)
        /// The picture's longer side is `share` of the frame's shorter side, on its edge colour.
        case centred(share: CGFloat)
        /// The site's own icon, `share` of the frame's shorter side, on the picture's edge
        /// colour. Without an icon: the well, as any link without a picture (never the card
        /// shrunk into the square).
        case siteIcon(share: CGFloat)
        /// The well (`LinkCover`'s own drawing).
        case well
    }

    public let treatment: Treatment
    /// The frame's width over its height when the frame follows the picture (the hero), else
    /// `nil`: the caller sizes the frame.
    public let frameAspect: CGFloat?

    static let logoShare: [CoverFrame: CGFloat] = [.thumbnail: 0.6, .card: 0.4, .hero: 0.3]
    /// What stays clear round a whole card, as a share of the frame's shorter side. The card's
    /// own flat margins are trimmed away first (`ContentExtent`), so this one inset is the only
    /// margin: the same generous size in every frame (but never under `CoverFit.minimumInset`).
    static let cardInset: [CoverFrame: CGFloat] = [.thumbnail: 0, .card: 0.06, .hero: 0.06]
    /// The site icon's share of a thumbnail.
    static let siteIconShare: CGFloat = 0.55

    /// The layout of a picture of `kind` (`nil`: none, or rejected) and `pictureAspect` (width
    /// over height) in `frame`.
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

/// The box a whole picture may take inside its frame.
enum CoverFit {
    /// The least margin in points: the rounded corners (radius 18 and 28) cut off 5 and 8 pt of a
    /// corner, so a card's text never touches them.
    static let minimumInset: CGFloat = 10

    /// The frame less `inset` (a share of its shorter side, at least `minimumInset`) on every side.
    static func room(in frame: CGSize, inset: CGFloat) -> CGSize {
        let margin = max(min(frame.width, frame.height) * inset, minimumInset)
        return CGSize(
            width: max(frame.width - 2 * margin, 0), height: max(frame.height - 2 * margin, 0)
        )
    }
}

/// Where a picture that fills its frame sits in it.
enum CoverCrop {
    /// The top-left corner of `pictureAspect`'s picture, scaled to cover `frame`, in the frame's
    /// space. The picture's `focus` (0…1, y down) is brought to the frame's middle as far as the
    /// picture still covers the frame.
    static func origin(pictureAspect: CGFloat, frame: CGSize, focus: CGPoint) -> CGPoint {
        let size = coveredSize(pictureAspect: pictureAspect, frame: frame)
        return CGPoint(
            x: clamp(frame.width / 2 - focus.x * size.width, size.width - frame.width),
            y: clamp(frame.height / 2 - focus.y * size.height, size.height - frame.height)
        )
    }

    /// The picture's size scaled until it covers `frame`.
    static func coveredSize(pictureAspect: CGFloat, frame: CGSize) -> CGSize {
        guard frame.width > 0, frame.height > 0, pictureAspect > 0 else {
            return frame
        }
        if pictureAspect > frame.width / frame.height {
            return CGSize(width: frame.height * pictureAspect, height: frame.height)
        }
        return CGSize(width: frame.width, height: frame.width / pictureAspect)
    }

    /// `value` kept between `-overflow` and 0: the picture never leaves a gap at the frame's edge.
    private static func clamp(_ value: CGFloat, _ overflow: CGFloat) -> CGFloat {
        min(0, max(-overflow, value))
    }
}

/// The corner of a frame: one radius per frame, so pictures of every kind look alike.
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
