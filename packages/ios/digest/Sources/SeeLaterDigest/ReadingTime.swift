import SeeLaterAPI

public enum ReadingTime {
    public static func minutes(_ type: LinkType?) -> Int {
        switch type {
        case .article:
            4
        case .video:
            8
        case .repo:
            3
        case .tool, .other, .unknown, nil:
            2
        }
    }
}
