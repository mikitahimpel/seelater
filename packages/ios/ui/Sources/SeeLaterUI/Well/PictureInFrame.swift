import SwiftUI

/// A photo always fills its frame, around its subject: a photo has no flat ground to carry on
/// beside it, so any room left round it would read as bands. A card or a logo sits whole on its
/// own flat edge colour, which is the same colour as its ground, so there is no seam. A video's
/// frame fills its video-shaped frame around the centre, so nothing of it is cut.
struct PictureInFrame: View {
    let picture: CoverPicture
    let layout: CoverLayout
    let frame: CGSize

    @Environment(\.displayScale) private var scale

    var body: some View {
        ZStack {
            if let edge = picture.flatEdge, layout.treatment.sitsWhole {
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
            filled(picture.image, focus: picture.focus)
        case .videoFrame:
            filled(picture.videoFrame, focus: CGPoint(x: 0.5, y: 0.5))
        case .fit(let inset):
            let room = CoverFit.room(in: frame, inset: inset)
            whole(picture.image, maxWidth: room.width, maxHeight: room.height)
        case .centred(let share):
            whole(picture.image, maxWidth: shorter * share, maxHeight: shorter * share)
        case .siteIcon, .well:
            EmptyView()
        }
    }

    private func filled(_ image: CGImage, focus: CGPoint) -> some View {
        let aspect = CGFloat(image.width) / CGFloat(image.height)
        let size = CoverCrop.coveredSize(pictureAspect: aspect, frame: frame)
        let origin = CoverCrop.origin(pictureAspect: aspect, frame: frame, focus: focus)
        return Image(decorative: image, scale: 1)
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

extension CoverLayout.Treatment {
    /// A card or a logo sits whole on its own edge colour; everything else covers the frame.
    var sitsWhole: Bool {
        switch self {
        case .fit, .centred: true
        case .fill, .videoFrame, .siteIcon, .well: false
        }
    }
}
