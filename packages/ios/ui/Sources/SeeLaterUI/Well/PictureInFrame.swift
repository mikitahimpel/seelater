import SwiftUI

struct PictureInFrame: View {
    let picture: CoverPicture
    let layout: CoverLayout
    let frame: CGSize

    @Environment(\.displayScale) private var scale

    var body: some View {
        ZStack {
            if let backdrop = backdrop {
                Color(cgColor: backdrop)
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
        case .siteIcon, .well:
            EmptyView()
        }
    }

    private var backdrop: CGColor? {
        guard layout.treatment != .fill || !fills else {
            return nil
        }
        return picture.backdrop(in: frame)
    }

    private var coveredSize: CGSize {
        CoverCrop.coveredSize(pictureAspect: picture.aspect, frame: frame)
    }

    private var fills: Bool {
        let pixels = CGSize(width: picture.image.width, height: picture.image.height)
        let isTooSoft = CoverSharpness.needsLetterbox(
            covered: coveredSize, imagePixels: pixels, scale: scale
        )
        let cutsTooMuch = CoverCrop.showsWhole(pictureAspect: picture.aspect, frame: frame)
        return !isTooSoft && !cutsTooMuch
    }

    @ViewBuilder private var fill: some View {
        if fills {
            filled(coveredSize)
        } else {
            letterboxed
        }
    }

    private var letterboxed: some View {
        whole(picture.image, maxWidth: frame.width, maxHeight: frame.height)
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
}
