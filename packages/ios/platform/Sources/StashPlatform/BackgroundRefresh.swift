#if os(iOS)
import BackgroundTasks
import Foundation

public enum BackgroundRefresh {
    @MainActor
    public static func register(
        identifier: String,
        work: @escaping @Sendable () async -> Void
    ) {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: identifier, using: nil) { task in
            nonisolated(unsafe) let task = task
            let running = Task {
                await work()
                task.setTaskCompleted(success: !Task.isCancelled)
            }
            task.expirationHandler = {
                running.cancel()
            }
        }
    }

    public static func schedule(identifier: String, notBefore date: Date) {
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = date
        try? BGTaskScheduler.shared.submit(request)
    }
}
#endif
