import SeeLaterAPI

public enum LinkStatusChange {
    public static func toggledDone(_ link: Link) -> LinkStatus {
        link.status == .done ? .seen : .done
    }

    public static func opened(_ link: Link) -> LinkStatus? {
        link.status == .new ? .seen : nil
    }

    static func input(_ status: LinkStatus) -> LinkStatusInput {
        LinkStatusInput(rawValue: status.rawValue)
    }
}
