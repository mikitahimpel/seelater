import SwiftUI

/// A picture from the web (a link's preview image, a tab's favicon) that fills its frame, over
/// the seed's `LinkCover` while it loads, when there is none, or when it fails.
public struct RemotePicture: View {
    let url: URL?
    let seed: String

    public init(url: URL?, seed: String) {
        self.url = url
        self.seed = seed
    }

    public var body: some View {
        LinkCover(seed: seed, image: url)
    }
}

/// A small square `LinkCover` with an app icon's corners, for rows.
public struct RemoteThumbnail: View {
    /// The corner radius of a thumbnail as a share of its side, close to an app icon's.
    private static var cornerShare: CGFloat { 0.22 }

    let url: URL?
    let seed: String
    let side: CGFloat

    public init(url: URL?, seed: String, side: CGFloat) {
        self.url = url
        self.seed = seed
        self.side = side
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: side * Self.cornerShare, style: .continuous)
        LinkCover(seed: seed, image: url)
            .frame(width: side, height: side)
            .clipShape(shape)
            .coverRim(shape)
    }
}
