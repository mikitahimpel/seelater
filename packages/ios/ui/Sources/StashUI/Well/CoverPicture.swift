import Foundation
import ImageIO
import SwiftUI

/// Which pictures may be a cover.
public enum CoverPictureRules {
    /// Narrower pictures are favicons or logos, which blur when drawn across a card.
    public static let minimumPixelWidth = 200
    /// The longest side over the shortest: beyond it a banner or a strip would show only its
    /// middle slice once filled into a card.
    public static let maximumAspect = 3.0

    /// Whether a picture of this size may be a cover. Otherwise the well is drawn.
    public static func accepts(pixelWidth: Int, pixelHeight: Int) -> Bool {
        guard pixelWidth >= minimumPixelWidth, pixelHeight > 0 else {
            return false
        }
        let longest = Double(max(pixelWidth, pixelHeight))
        let shortest = Double(min(pixelWidth, pixelHeight))
        return longest / shortest <= maximumAspect
    }
}

/// A decoded cover picture and its pixel aspect.
struct CoverPicture: Equatable, @unchecked Sendable {
    let image: CGImage

    var aspect: CGFloat {
        CGFloat(image.width) / CGFloat(image.height)
    }

    /// Downloads and decodes `url`, or `nil` when it fails or `CoverPictureRules` rejects it.
    static func load(_ url: URL) async -> CoverPicture? {
        guard let (data, response) = try? await URLSession.shared.data(from: url) else {
            return nil
        }
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            return nil
        }
        return decode(data)
    }

    static func decode(_ data: Data) -> CoverPicture? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
            CoverPictureRules.accepts(pixelWidth: image.width, pixelHeight: image.height)
        else {
            return nil
        }
        return CoverPicture(image: image)
    }
}
