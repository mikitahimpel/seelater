import SwiftUI

struct PictureInFrame: View {
    private static let iconCornerShare: CGFloat = 0.22

    let picture: CoverPicture
    let layout: CoverLayout
    let frame: CGSize
    var siteIcon: CGImage?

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

    private var fill: some View {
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
        Image(decorative: image, scale: 1)
            .resizable()
            .interpolation(.high)
            .aspectRatio(CGFloat(image.width) / CGFloat(image.height), contentMode: .fit)
            .frame(maxWidth: maxWidth, maxHeight: maxHeight)
    }

    private func icon(_ image: CGImage, side: CGFloat) -> some View {
        whole(image, maxWidth: side, maxHeight: side)
            .clipShape(.rect(cornerRadius: side * Self.iconCornerShare, style: .continuous))
    }
}
