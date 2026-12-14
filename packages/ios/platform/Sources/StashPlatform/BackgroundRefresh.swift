#if os(iOS)
import BackgroundTasks
import Foundation

/// One `BGAppRefreshTask`: iOS wakes the app for a short while, at a time of its choosing after
/// the earliest date asked for. The identifier must be listed in the Info.plist
/// (`BGTaskSchedulerPermittedIdentifiers`) and registered before the app finishes launching.
public enum BackgroundRefresh {
    /// Registers `work` for the task `identifier`. `work` gets the task's own cancellation: iOS
    /// ends the task when its time is up, and the work is cancelled then.
    @MainActor
    public static func register(
        identifier: String,
        work: @escaping @Sendable () async -> Void
    ) {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: identifier, using: nil) { task in
            // The handler runs on a background queue; the task object is only used from here
            // and from the work's end.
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

    /// Asks for the next run no earlier than `date`. A request with the same identifier replaces
    /// the previous one. iOS may refuse (Background App Refresh off, Low Power Mode): then the
    /// app refreshes only when opened, which is fine.
    public static func schedule(identifier: String, notBefore date: Date) {
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = date
        try? BGTaskScheduler.shared.submit(request)
    }
}
#endif
