import CoreGraphics

enum CoverSharpness {
    static let maxUpscale: CGFloat = 1.5

    static func reach(of image: CGImage, scale: CGFloat) -> CGSize {
        let factor = maxUpscale / max(scale, 1)
        return CGSize(width: CGFloat(image.width) * factor, height: CGFloat(image.height) * factor)
    }

    static func needsLetterbox(covered: CGSize, imagePixels: CGSize, scale: CGFloat) -> Bool {
        covered.width * scale > imagePixels.width * maxUpscale
            || covered.height * scale > imagePixels.height * maxUpscale
    }
}
