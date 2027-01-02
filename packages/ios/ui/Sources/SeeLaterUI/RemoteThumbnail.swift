import SwiftUI

public struct RemotePicture: View {
    let url: URL?
    let seed: String
    let frame: CoverFrame
    let isVideo: Bool
    let omitsWeakPicture: Bool

    /// `omitsWeakPicture` lays the place out without a cover when the link has no picture or one
    /// too small to fill the frame well, instead of the well or a small picture on a flat fill.
    /// `isVideo` makes a link that names a picture video-shaped (`CoverFrame.videoAspect`).
    public init(
        url: URL?, seed: String, frame: CoverFrame, isVideo: Bool = false,
        omitsWeakPicture: Bool = false
    ) {
        self.url = url
        self.seed = seed
        self.frame = frame
        self.isVideo = isVideo
        self.omitsWeakPicture = omitsWeakPicture
    }

    public var body: some View {
        LinkCover(
            seed: seed, image: url, frame: frame, isVideo: isVideo,
            omitsWeakPicture: omitsWeakPicture
        )
    }
}

/// A square of `side`, or for a video that names a picture a 16:9 tile `side` wide, so the
/// text beside it keeps its column.
public struct RemoteThumbnail: View {
    let url: URL?
    let fallbackURL: URL?
    let seed: String
    let side: CGFloat
    let pageURL: String?
    let isVideo: Bool

    public init(
        url: URL?, fallbackURL: URL? = nil, seed: String, side: CGFloat, pageURL: String? = nil,
        isVideo: Bool = false
    ) {
        self.url = url
        self.fallbackURL = fallbackURL
        self.seed = seed
        self.side = side
        self.pageURL = pageURL
        self.isVideo = isVideo
    }

    public var body: some View {
        let namesPicture = url != nil || fallbackURL != nil
        let aspect = CoverFrame.thumbnail.aspect(namesPicture: namesPicture, isVideo: isVideo) ?? 1
        LinkCover(
            seed: seed, image: url, fallbackImage: fallbackURL, pageURL: pageURL,
            frame: .thumbnail, isVideo: isVideo
        )
            .frame(width: side, height: side / aspect)
    }
}
