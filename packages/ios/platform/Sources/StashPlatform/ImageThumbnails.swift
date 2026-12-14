import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Fetches a picture from the web and makes it a small JPEG, for a widget to draw from a file:
/// a widget has no network of its own and only a little memory.
public enum ImageThumbnails {
    /// How long one picture may take; a refresh in the background has little time.
    private static let timeout: TimeInterval = 15
    private static let jpegQuality = 0.8

    /// The picture at `url` with its longer side at most `maxPixelSize`, or `nil` when it can't
    /// be fetched or read.
    public static func fetch(_ url: URL, maxPixelSize: Int) async -> Data? {
        var request = URLRequest(url: url)
        request.timeoutInterval = timeout
        guard let (data, _) = try? await URLSession.shared.data(for: request) else {
            return nil
        }
        return downsample(data, maxPixelSize: maxPixelSize)
    }

    /// `data` as a JPEG no larger than `maxPixelSize` on its longer side.
    public static func downsample(_ data: Data, maxPixelSize: Int) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else {
            return nil
        }
        let output = NSMutableData()
        let type = UTType.jpeg.identifier as CFString
        guard let destination = CGImageDestinationCreateWithData(output, type, 1, nil) else {
            return nil
        }
        let properties: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: jpegQuality]
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            return nil
        }
        return output as Data
    }
}
