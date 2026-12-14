import StashAPI

/// A rough time to get through a link, by its type. Links carry no length, so this is a calm
/// guess for the reminder's line ("about 9 minutes"), never shown as a promise per link.
public enum ReadingTime {
    /// Minutes for one link of `type`: a typical article, a short video, a look at a repo's
    /// README or a tool's page.
    public static func minutes(_ type: LinkType?) -> Int {
        switch type {
        case .article:
            4
        case .video:
            8
        case .repo:
            3
        case .tool, .other, nil:
            2
        }
    }
}
