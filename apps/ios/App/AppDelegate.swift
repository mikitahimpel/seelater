import SeeLaterDigest
import SeeLaterPlatform
import UIKit
import UserNotifications

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        // The task must be registered before launching ends, or iOS drops its runs.
        BackgroundRefresh.register(identifier: TodayWiring.refreshTaskID) {
            await Self.refreshToday()
        }
        return true
    }

    func application(
        _ application: UIApplication,
        handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) {
        guard let uploader = AppServices.uploader(for: identifier) else {
            completionHandler()
            return
        }
        // UIKit hands over the handler on the main thread, and the uploader calls it there.
        nonisolated(unsafe) let complete = completionHandler
        uploader.handleBackgroundEvents {
            complete()
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let userInfo = response.notification.request.content.userInfo
        guard userInfo[EveningReminder.opensKey] as? String == EveningReminder.opensToday else {
            return
        }
        await MainActor.run {
            AppServices.router.showToday()
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    @MainActor
    private static func refreshToday() async {
        guard case .success(let wiring) = AppServices.wiring else {
            return
        }
        await AppServices.today.refreshInBackground(
            configuration: wiring.configuration,
            credentials: wiring.credentials
        )
    }
}
