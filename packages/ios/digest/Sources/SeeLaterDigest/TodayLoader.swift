import Foundation
import SeeLaterAPI
import SeeLaterPlatform

public struct TodayLoader: Sendable {
    static let inboxLimit = 100

    let service: any DigestService

    public init(service: any DigestService) {
        self.service = service
    }

    public func load(
        now: Date = AppClock.now,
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
