import Foundation
import SeeLaterAPI

public struct SearchFilters: Sendable, Equatable {
    public var text: String?
    public var since: Date?
    public var until: Date?
    public var deviceID: DeviceID?
    public var space: SpaceName?
    public var tags: [TagName]
    public var status: LinkStatusInput?

    public init(
        text: String? = nil,
        since: Date? = nil,
        until: Date? = nil,
        deviceID: DeviceID? = nil,
        space: SpaceName? = nil,
        tags: [TagName] = [],
        status: LinkStatusInput? = nil
    ) {
        self.text = text
        self.since = since
        self.until = until
        self.deviceID = deviceID
        self.space = space
        self.tags = tags
        self.status = status
    }

    public func accepts(_ link: Link) -> Bool {
        if let since, link.createdAt < since {
            return false
        }
        if let until, link.createdAt >= until {
            return false
        }
        if let deviceID, link.sourceDeviceId != deviceID {
            return false
        }
        if let space, link.space?.name.caseInsensitiveCompare(space) != .orderedSame {
            return false
        }
        let linkTags = link.tags.map { $0.lowercased() }
        if !tags.allSatisfy({ linkTags.contains($0.lowercased()) }) {
            return false
        }
        if let status, !Self.matches(link.status, status) {
            return false
        }
        return true
    }

    private static func matches(_ status: LinkStatus, _ wanted: LinkStatusInput) -> Bool {
        switch wanted {
        case .new: status == .new
        case .seen: status == .seen
        case .done, .archived: status == .done
        case .unknown: false
        }
    }
}
