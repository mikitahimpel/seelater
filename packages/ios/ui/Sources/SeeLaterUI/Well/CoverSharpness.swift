import CoreGraphics

/// How large a card or a logo, shown whole, may be drawn. A photo always fills its frame, however
/// soft, because room beside a photo reads as bands.
enum CoverSharpness {
    static let maxUpscale: CGFloat = 1.5

    static func reach(of image: CGImage, scale: CGFloat) -> CGSize {
        let factor = maxUpscale / max(scale, 1)
        return CGSize(width: CGFloat(image.width) * factor, height: CGFloat(image.height) * factor)
    }
}
