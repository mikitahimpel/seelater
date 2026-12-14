import Foundation
import StashAPI

/// What Today asks of the api. `StashDigestService` is the live one; tests, SwiftUI previews and
/// the app's demo launch use `SampleDigestService`.
public protocol DigestService: Sendable {
    /// The latest digest, or `nil` while none was built yet (a new account).
    func latestDigest() async throws(DigestFailure) -> Digest?
    /// The links with these ids as they are now; a deleted one is left out.
    func links(_ ids: [LinkID]) async throws(DigestFailure) -> [Link]
    /// The newest links that are not done, at most `limit`.
    func inbox(limit: Int) async throws(DigestFailure) -> [Link]
    func setStatus(_ status: LinkStatusInput, of id: LinkID) async throws(DigestFailure) -> Link
}

/// `DigestService` over the generated client.
public struct StashDigestService: DigestService {
    let client: StashClient

    public init(client: StashClient) {
        self.client = client
    }

    public func latestDigest() async throws(DigestFailure) -> Digest? {
        do {
            return try await client.digest.latest()
        } catch {
            switch error {
            case .notFound:
                return nil
            case .unauthorized:
                throw .unauthorized
            case .unexpected(let failure):
                throw DigestFailure(failure)
            }
        }
    }

    public func links(_ ids: [LinkID]) async throws(DigestFailure) -> [Link] {
        guard !ids.isEmpty else {
            return []
        }
        let joined = ids.map(\.rawValue).joined(separator: ",")
        do {
            return try await client.links.list(ids: joined, limit: ids.count).items
        } catch {
            throw DigestFailure(error)
        }
    }

    public func inbox(limit: Int) async throws(DigestFailure) -> [Link] {
        do {
            return try await client.links.list(done: false, limit: limit, sort: .recent).items
        } catch {
            throw DigestFailure(error)
        }
    }

    public func setStatus(_ status: LinkStatusInput, of id: LinkID) async throws(DigestFailure)
        -> Link
    {
        do {
            return try await client.links.update(id: id, LinkPatch(status: status))
        } catch {
            throw DigestFailure(error)
        }
    }
}
