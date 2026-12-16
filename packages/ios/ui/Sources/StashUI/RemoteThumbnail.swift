import SwiftUI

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
