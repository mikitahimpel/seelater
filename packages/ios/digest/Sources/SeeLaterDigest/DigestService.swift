import Foundation
import SeeLaterAPI

public protocol DigestService: Sendable {
    func latestDigest() async throws(DigestFailure) -> Digest?
    func links(_ ids: [LinkID]) async throws(DigestFailure) -> [Link]
    func inbox(limit: Int) async throws(DigestFailure) -> [Link]
    func setStatus(_ status: LinkStatusInput, of id: LinkID) async throws(DigestFailure) -> Link
}

public struct SeeLaterDigestService: DigestService {
    let client: SeeLaterClient

    public init(client: SeeLaterClient) {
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
