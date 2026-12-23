import SwiftUI

struct PictureInFrame: View {
    private static let iconCornerShare: CGFloat = 0.22
    private static let backdropBlur: CGFloat = 24
    private static let backdropDim: Double = 0.15

    let picture: CoverPicture
    let layout: CoverLayout
    let frame: CGSize
    var siteIcon: CGImage?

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
            fill
        case .fit(let inset):
            let room = CoverFit.room(in: frame, inset: inset)
            whole(picture.image, maxWidth: room.width, maxHeight: room.height)
        case .centred(let share):
            whole(picture.image, maxWidth: shorter * share, maxHeight: shorter * share)
        case .siteIcon(let share):
            if let siteIcon {
                icon(siteIcon, side: shorter * share)
            }
        case .well:
            EmptyView()
        }
    }

    @ViewBuilder private var fill: some View {
        let size = CoverCrop.coveredSize(pictureAspect: picture.aspect, frame: frame)
        let pixels = CGSize(width: picture.image.width, height: picture.image.height)
        if CoverSharpness.needsLetterbox(covered: size, imagePixels: pixels, scale: scale) {
            letterboxed
        } else {
            filled(size)
        }
    }

    private var letterboxed: some View {
        ZStack {
            Image(decorative: picture.image, scale: 1)
                .resizable()
                .scaledToFill()
                .frame(width: frame.width, height: frame.height)
                .blur(radius: Self.backdropBlur)
                .brightness(-Self.backdropDim)
                .clipped()
            whole(picture.image, maxWidth: frame.width, maxHeight: frame.height)
        }
    }

    private func filled(_ size: CGSize) -> some View {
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

    private func icon(_ image: CGImage, side: CGFloat) -> some View {
        whole(image, maxWidth: side, maxHeight: side)
            .clipShape(.rect(cornerRadius: side * Self.iconCornerShare, style: .continuous))
    }
}
