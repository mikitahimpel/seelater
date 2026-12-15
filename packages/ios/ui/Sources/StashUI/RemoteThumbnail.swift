import SwiftUI

/// A picture from the web (a link's preview image) in a `CoverFrame` (`card` or `hero`), over the
/// seed's `LinkCover` while it loads, when there is none, or when it fails. The caller sizes a
/// card; a hero's height follows the picture.
public struct RemotePicture: View {
    let url: URL?
    let seed: String
    let frame: CoverFrame

    public init(url: URL?, seed: String, frame: CoverFrame) {
        self.url = url
        self.seed = seed
        self.frame = frame
    }

    public var body: some View {
        LinkCover(seed: seed, image: url, frame: frame)
    }
}

/// A `thumbnail` frame: a small square `LinkCover` for rows. `pageURL` lets a card-shaped
/// picture give way to its site's icon.
public struct RemoteThumbnail: View {
    let url: URL?
    let fallbackURL: URL?
    let seed: String
    let side: CGFloat
    let pageURL: String?

    public init(
        url: URL?, fallbackURL: URL? = nil, seed: String, side: CGFloat, pageURL: String? = nil
    ) {
        self.url = url
        self.fallbackURL = fallbackURL
        self.seed = seed
        self.side = side
        self.pageURL = pageURL
    }

    public var body: some View {
        LinkCover(
            seed: seed, image: url, fallbackImage: fallbackURL, pageURL: pageURL, frame: .thumbnail
        )
            .frame(width: side, height: side)
    }
}
