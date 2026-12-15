import SwiftUI

/// A picture in a frame of another shape. Close in shape, it fills the frame. Far off (a GitHub
/// card of 2:1 with its text, in a square row cover), filling would cut the text, so the whole
/// picture sits in the middle over a blurred, filled copy of itself.
struct PictureInFrame: View {
    /// How far the picture's aspect may be from the frame's before it is fitted, not filled:
    /// past this the fill would cut more than about a sixth off each side.
    static let fillTolerance: CGFloat = 1.4
    /// The blur of the copy behind a fitted picture, so it reads as its colour, not its content.
    private static let backdropBlur: CGFloat = 24

    let picture: CoverPicture
    let frame: CGSize

    var body: some View {
        let image = Image(decorative: picture.image, scale: 1).resizable()
        if Self.fills(pictureAspect: picture.aspect, frame: frame) {
            image
                .aspectRatio(picture.aspect, contentMode: .fill)
                .frame(width: frame.width, height: frame.height)
        } else {
            ZStack {
                image
                    .aspectRatio(picture.aspect, contentMode: .fill)
                    .frame(width: frame.width, height: frame.height)
                    .blur(radius: Self.backdropBlur, opaque: true)
                image
                    .aspectRatio(picture.aspect, contentMode: .fit)
                    .frame(width: frame.width, height: frame.height)
            }
        }
    }

    /// Whether a picture of this aspect fills a frame of this size, or is fitted into it.
    static func fills(pictureAspect: CGFloat, frame: CGSize) -> Bool {
        guard frame.width > 0, frame.height > 0, pictureAspect > 0 else {
            return true
        }
        let frameAspect = frame.width / frame.height
        let ratio = max(pictureAspect, frameAspect) / min(pictureAspect, frameAspect)
        return ratio <= fillTolerance
    }
}
