import SwiftUI

/// A photo always fills its frame, around its subject: a photo has no flat ground to carry on
/// beside it, so any room left round it would read as bands. A card or a logo sits whole on its
/// own flat edge colour, which is the same colour as its ground, so there is no seam.
struct PictureInFrame: View {
    let picture: CoverPicture
    let layout: CoverLayout
    let frame: CGSize

    @Environment(\.displayScale) private var scale

    var body: some View {
        ZStack {
            if let edge = picture.flatEdge, layout.treatment != .fill {
                Color(cgColor: edge)
            }
            content
        }
        .frame(width: frame.width, height: frame.height)
        .clipped()
    }

    @ViewBuilder private var content: some View {
        let shorter = min(frame.width, frame.height)
        switch layout.treatment {
        case .fill:
            filled
        case .fit(let inset):
            let room = CoverFit.room(in: frame, inset: inset)
            whole(picture.image, maxWidth: room.width, maxHeight: room.height)
        case .centred(let share):
            whole(picture.image, maxWidth: shorter * share, maxHeight: shorter * share)
        case .siteIcon, .well:
            EmptyView()
        }
    }

    private var filled: some View {
        let size = CoverCrop.coveredSize(pictureAspect: picture.aspect, frame: frame)
        let origin = CoverCrop.origin(
            pictureAspect: picture.aspect, frame: frame, focus: picture.focus
        )
        return Image(decorative: picture.image, scale: 1)
            .resizable()
            .interpolation(.high)
            .frame(width: size.width, height: size.height)
            .position(x: origin.x + size.width / 2, y: origin.y + size.height / 2)
            .frame(width: frame.width, height: frame.height, alignment: .topLeading)
    }

    private func whole(_ image: CGImage, maxWidth: CGFloat, maxHeight: CGFloat) -> some View {
        let reach = CoverSharpness.reach(of: image, scale: scale)
        return Image(decorative: image, scale: 1)
            .resizable()
            .interpolation(.high)
            .aspectRatio(CGFloat(image.width) / CGFloat(image.height), contentMode: .fit)
            .frame(maxWidth: min(maxWidth, reach.width), maxHeight: min(maxHeight, reach.height))
    }
}
