import Foundation
import StashAPI

/// Puts Today together from the api: the latest digest, its highlights as they are now, and the
/// newest Inbox links. Shared by the Today screen and the background refresh.
public struct TodayLoader: Sendable {
    /// The api's largest page: the newest links of a day fit in it.
    static let inboxLimit = 100

    let service: any DigestService

    public init(service: any DigestService) {
        self.service = service
    }

    /// `finished` is how many of the day's picks are read already; they keep their places.
    public func load(
        now: Date = Date(),
        finished: Int = 0
    ) async throws(DigestFailure) -> Today {
        let digest = try await service.latestDigest()
        let highlightIDs = digest?.highlights.map(\.linkId) ?? []
        let current = try await service.links(highlightIDs)
        let inbox = try await service.inbox(limit: Self.inboxLimit)
        return Today.make(
            digest: digest,
            current: current,
            inbox: inbox,
            now: now,
            finished: finished
        )
    }
}
