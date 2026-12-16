import Foundation
import Synchronization

public struct TransferOutcome: Sendable, Equatable {
    public let taskDescription: String?
    public let statusCode: Int?
    public let errorDescription: String?

    public init(taskDescription: String?, statusCode: Int?, errorDescription: String?) {
        self.taskDescription = taskDescription
        self.statusCode = statusCode
        self.errorDescription = errorDescription
    }
}

public final class BackgroundTransfer: NSObject, URLSessionTaskDelegate, Sendable {
    public let identifier: String
    private let onOutcome: @Sendable (TransferOutcome) -> Void
    private let session = Mutex<URLSession?>(nil)
    private let finishedEvents = Mutex<FinishedEvents>(.pending)

    public init(
        identifier: String,
        appGroupID: String,
        onOutcome: @escaping @Sendable (TransferOutcome) -> Void
    ) {
        self.identifier = identifier
        self.onOutcome = onOutcome
        super.init()
        let configuration = URLSessionConfiguration.background(withIdentifier: identifier)
        configuration.sharedContainerIdentifier = appGroupID
        configuration.sessionSendsLaunchEvents = true
        configuration.isDiscretionary = false
        let created = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
        session.withLock { $0 = created }
    }

    public func upload(_ request: URLRequest, fromFile file: URL, description: String) {
        guard let session = session.withLock({ $0 }) else {
            return
        }
        let task = session.uploadTask(with: request, fromFile: file)
        task.taskDescription = description
        task.resume()
    }

    public func runningDescriptions() async -> Set<String> {
        guard let session = session.withLock({ $0 }) else {
            return []
        }
        let tasks = await session.allTasks
        return Set(tasks.compactMap(\.taskDescription))
    }

    public func setFinishedEventsHandler(_ handler: @escaping @MainActor @Sendable () -> Void) {
        let deliveredAlready = finishedEvents.withLock { state in
            if case .finished = state {
                state = .pending
                return true
            }
            state = .waiting(handler)
            return false
        }
        if deliveredAlready {
            Self.callOnMain(handler)
        }
    }

    public func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didCompleteWithError error: (any Error)?
    ) {
        let response = task.response as? HTTPURLResponse
        let outcome = TransferOutcome(
            taskDescription: task.taskDescription,
            statusCode: response?.statusCode,
            errorDescription: error?.localizedDescription
        )
        onOutcome(outcome)
    }

    public func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        let handler = finishedEvents.withLock { state -> (@MainActor @Sendable () -> Void)? in
            if case .waiting(let handler) = state {
                state = .pending
                return handler
            }
            state = .finished
            return nil
        }
        if let handler {
            Self.callOnMain(handler)
        }
    }

    private static func callOnMain(_ handler: @escaping @MainActor @Sendable () -> Void) {
        Task { @MainActor in
            handler()
        }
    }
}

private enum FinishedEvents: Sendable {
    case pending
    case waiting(@MainActor @Sendable () -> Void)
    case finished
}
