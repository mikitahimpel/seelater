import SeeLaterAPI

public enum FeedKind: String, CaseIterable, Identifiable, Sendable {
    case inbox
    case new
    case done

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .inbox:
            "Inbox"
        case .new:
            "New"
        case .done:
            "Done"
        }
    }

    public var systemImage: String {
        switch self {
        case .inbox:
            "tray"
        case .new:
            "circlebadge"
        case .done:
            "checkmark.circle"
        }
    }

    public func shows(_ status: LinkStatus) -> Bool {
        switch self {
        case .inbox:
            status != .done
        case .new:
            status == .new
        case .done:
            status == .done
        }
    }

    var statusFilter: LinkStatusInput? {
        switch self {
        case .inbox:
            nil
        case .new:
            .new
        case .done:
            .done
        }
    }

    var doneFilter: Bool? {
        self == .inbox ? false : nil
    }
}
