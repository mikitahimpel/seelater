import Foundation
import SeeLaterAPI

public enum OpenTabsFailure: Error, Sendable, Equatable {
    case unauthorized
    case notFound
    case rateLimited
    case unreachable
    case unexpected(String)

    public var message: String {
        switch self {
        case .unauthorized:
            "This iPhone is signed out."
        case .notFound:
            "That tab is gone already."
        case .rateLimited:
            "Too many requests. Wait a moment and try again."
        case .unreachable:
            "SeeLater can't be reached. Check the connection and try again."
        case .unexpected:
            "Something went wrong. Try again."
        }
    }

    init(_ failure: SeeLaterFailure) {
        switch failure {
        case .transport:
            self = .unreachable
        default:
            self = .unexpected(String(describing: failure))
        }
    }
}

public protocol OpenTabsService: Sendable {
    func all() async throws(OpenTabsFailure) -> AllTabs
    func markDone(_ tab: ArchiveTab) async throws(OpenTabsFailure) -> Link
    func save(_ tab: SaveLinkInput) async throws(OpenTabsFailure) -> LinkID
}

public struct SeeLaterOpenTabsService: OpenTabsService {
    let client: SeeLaterClient

    public init(client: SeeLaterClient) {
        self.client = client
    }

    public func all() async throws(OpenTabsFailure) -> AllTabs {
        do {
            return try await client.tabs.list()
        } catch {
            switch error {
            case .unauthorized:
                throw .unauthorized
            case .unexpected(let failure):
                throw OpenTabsFailure(failure)
            }
        }
    }

    public func markDone(_ tab: ArchiveTab) async throws(OpenTabsFailure) -> Link {
        do {
            return try await client.tabs.archive(tab).link
        } catch {
            switch error {
            case .unauthorized:
                throw .unauthorized
            case .notFound:
                throw .notFound
            case .rateLimited:
                throw .rateLimited
            case .unexpected(let failure):
                throw OpenTabsFailure(failure)
            }
        }
    }

    public func save(_ tab: SaveLinkInput) async throws(OpenTabsFailure) -> LinkID {
        do {
            return try await client.links.save(tab).id
        } catch {
            switch error {
            case .unauthorized:
                throw .unauthorized
            case .rateLimited:
                throw .rateLimited
            case .unexpected(let failure):
                throw OpenTabsFailure(failure)
            }
        }
    }
}
