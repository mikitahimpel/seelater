import Foundation
import SeeLaterAPI

public enum LiveChange: Sendable {
    case event(LinkEvent)
    case reconnected
    case caughtUp([Link])
}

@MainActor
public final class LiveUpdates {
    public struct Timings: Sendable {
        public var reconnectFirst: Duration
        public var reconnectMax: Duration

        public init(reconnectFirst: Duration, reconnectMax: Duration) {
            self.reconnectFirst = reconnectFirst
            self.reconnectMax = reconnectMax
        }

        public static let standard = Timings(
            reconnectFirst: .seconds(1),
            reconnectMax: .seconds(30)
        )
    }

    public static let catchUpMaxPages = 5
    public static let catchUpOverlap: TimeInterval = 5

    private let events: @Sendable () -> AsyncThrowingStream<LinkEvent, any Error>
    private let service: any LinksService
    private let timings: Timings
    public private(set) var lastEventAt: Date?

    public init(
        events: @escaping @Sendable () -> AsyncThrowingStream<LinkEvent, any Error>,
        service: any LinksService,
        timings: Timings = .standard
    ) {
        self.events = events
        self.service = service
        self.timings = timings
    }

    public convenience init(client: SeeLaterClient, service: any LinksService) {
        self.init(events: { client.events() }, service: service)
    }

    public func run(deliver: @MainActor (LiveChange) -> Void) async {
        var wait = timings.reconnectFirst
        while !Task.isCancelled {
            do {
                for try await event in events() {
                    let opened = await receive(event, deliver: deliver)
                    if opened {
                        wait = timings.reconnectFirst
                    }
                }
            } catch {
            }
            guard !Task.isCancelled else {
                return
            }
            try? await Task.sleep(for: wait)
            wait = min(wait * 2, timings.reconnectMax)
        }
    }

    private func receive(
        _ event: LinkEvent,
        deliver: @MainActor (LiveChange) -> Void
    ) async -> Bool {
        let previous = lastEventAt
        lastEventAt = event.at ?? lastEventAt
        deliver(.event(event))
        guard case .streamReady = event else {
            return false
        }
        guard let previous else {
            return true
        }
        deliver(.reconnected)
        let changed = await catchUp(from: previous)
        if !changed.isEmpty {
            deliver(.caughtUp(changed))
        }
        return true
    }

    func catchUp(from date: Date) async -> [Link] {
        let since = date.addingTimeInterval(-Self.catchUpOverlap)
        var changed: [Link] = []
        var cursor: String?
        for _ in 0..<Self.catchUpMaxPages {
            guard let page = try? await service.changedPage(since: since, cursor: cursor) else {
                break
            }
            changed.append(contentsOf: page.items)
            guard let next = page.nextCursor else {
                break
            }
            cursor = next
        }
        return changed
    }
}

extension LinkEvent {
    public var at: Date? {
        switch self {
        case .linkUpdated(let event):
            event.at
        case .linkDeleted(let event):
            event.at
        case .tabsUpdated(let event):
            event.at
        case .deviceUpdated(let event):
            event.at
        case .streamReady(let event):
            event.at
        case .unknown:
            nil
        }
    }
}
