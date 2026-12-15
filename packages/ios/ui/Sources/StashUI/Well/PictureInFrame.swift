import SwiftUI

/// A picture in its frame. A photo fills the frame, cropped at the edges as photos are. A
/// picture with a flat-coloured edge (a GitHub card of text, a logo, an avatar on white) is shown
/// whole, on its own edge colour, so the frame looks like the picture's own background going on
/// and no text is cut.
struct PictureInFrame: View {
    let picture: CoverPicture
    let frame: CGSize

    var body: some View {
        let image = Image(decorative: picture.image, scale: 1).resizable()
        if let edge = picture.flatEdge {
            ZStack {
                Color(cgColor: edge)
                image
                    .aspectRatio(picture.aspect, contentMode: .fit)
                    .padding(Self.inset(for: frame))
            }
            .frame(width: frame.width, height: frame.height)
        } else {
            image
                .aspectRatio(picture.aspect, contentMode: .fill)
                .frame(width: frame.width, height: frame.height)
        }
    }

    /// Room round a fitted picture: none on a small cover, where every point counts; a little on
    /// a large one, so a card's text never touches the rounded corners.
    static func inset(for frame: CGSize) -> CGFloat {
        min(frame.width, frame.height) < 120 ? 0 : 8
    }
}
