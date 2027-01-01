import CoreGraphics

enum CoverSharpness {
    static let maxUpscale: CGFloat = 1.5
    /// A photo filling its frame may stretch further than one shown whole: stopped at 1.5, a photo
    /// just short of the frame sits inside a thin ring that reads as a frame around it. Up to 2
    /// device pixels per picture pixel a photo stays acceptable; past that it is clearly smaller
    /// than the frame when shown whole, so it no longer looks framed.
    static let maxFillUpscale: CGFloat = 2

    static func reach(of image: CGImage, scale: CGFloat) -> CGSize {
        let factor = maxUpscale / max(scale, 1)
        return CGSize(width: CGFloat(image.width) * factor, height: CGFloat(image.height) * factor)
    }

    static func needsLetterbox(covered: CGSize, imagePixels: CGSize, scale: CGFloat) -> Bool {
        covered.width * scale > imagePixels.width * maxFillUpscale
            || covered.height * scale > imagePixels.height * maxFillUpscale
    }
}
