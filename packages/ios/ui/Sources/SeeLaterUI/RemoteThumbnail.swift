import SwiftUI

public struct RemotePicture: View {
    let url: URL?
    let seed: String
    let frame: CoverFrame
    let omitsWeakPicture: Bool

    /// `omitsWeakPicture` lays the place out without a cover when the link has no picture or one
    /// too small to fill the frame well, instead of the well or a small picture on a flat fill.
    public init(url: URL?, seed: String, frame: CoverFrame, omitsWeakPicture: Bool = false) {
        self.url = url
        self.seed = seed
        self.frame = frame
        self.omitsWeakPicture = omitsWeakPicture
    }

    public var body: some View {
        LinkCover(seed: seed, image: url, frame: frame, omitsWeakPicture: omitsWeakPicture)
    }
}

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
