import Foundation
import StashAPI
import StashAuth
import StashDigest
import StashPlatform

/// Where Today goes after each refresh: the snapshot in the App Group (the widget's and the
/// reminder's source), the widget's timeline, the evening notification and the next background
/// refresh.
@MainActor
final class TodayWiring {
    /// `<bundle id>.today-refresh`, as `BGTaskSchedulerPermittedIdentifiers` in project.yml
    /// lists it.
    static var refreshTaskID: String {
        "\(Bundle.main.bundleIdentifier ?? "link.seelater.ios").today-refresh"
    }
    /// How long before the reminder the background refresh asks to run, so its count is fresh.
    static let refreshLead: TimeInterval = 60 * 60
    /// The soonest a background refresh may run again after one ran, when the reminder is off:
    /// enough to keep the widget about a day fresh without asking iOS for much.
    static let refreshInterval: TimeInterval = 4 * 60 * 60

    /// `nil` when the build has no App Group (unsigned): Today then lives in memory only.
    let directory: URL?
    let notifications: any LocalNotifying
    let reminder: ReminderModel

    /// `keepsReminderSettings` false holds the reminder's settings in memory only, so every demo
    /// launch starts with the reminder off, as a fresh install does.
    init(directory: URL?, notifications: any LocalNotifying, keepsReminderSettings: Bool) {
        self.directory = directory
        self.notifications = notifications
        let store = directory.map(TodayStore.init(directory:))
        self.reminder = ReminderModel(
            notifications: notifications,
            directory: keepsReminderSettings ? directory : nil,
            latestToday: { store?.load() }
        )
    }

    /// The snapshot's folder in the App Group, which also holds the reminder's settings.
    static func make(isDemo: Bool) -> TodayWiring {
        let appGroupID = try? AppConfiguration.fromMainBundle().appGroupID
        let folder = appGroupID.flatMap { appGroupID in
            try? SharedContainer.directory(appGroupID: appGroupID, named: TodayStore.folderName)
        }
        return TodayWiring(
            directory: folder,
            notifications: SystemNotifications(),
            keepsReminderSettings: !isDemo
        )
    }

    var store: TodayStore? {
        directory.map(TodayStore.init(directory:))
    }

    /// The picks' pictures, saved for the widget.
    var covers: TodayCovers? {
        directory.map(TodayCovers.init(directory:))
    }

    /// The last snapshot, shown while Today loads or offline.
    func cached() -> Today? {
        store?.load()
    }

    /// Keeps `today` for the widget and the reminder.
    func publish(_ today: Today) async {
        try? store?.save(today)
        // The widget redraws now with the abstract covers, and again once the pictures are in.
        WidgetTimelines.reloadAll()
        await EveningReminder(notifications: notifications)
            .update(settings: reminder.settings, today: today)
        scheduleRefresh()
        await covers?.refresh(for: today.picks) { url in
            await ImageThumbnails.fetch(url, maxPixelSize: TodayCovers.maxPixelSize)
        }
        WidgetTimelines.reloadAll()
    }

    /// Signed out: nothing of the account stays on the Home Screen or in a notification.
    func clear() async {
        store?.clear()
        covers?.clear()
        WidgetTimelines.reloadAll()
        await EveningReminder(notifications: notifications).cancel()
    }

    /// Asks iOS for the next background refresh: an hour before the reminder when it is on,
    /// otherwise a few hours from now.
    func scheduleRefresh(now: Date = Date()) {
        #if os(iOS)
        let date = refreshBeforeReminder(now: now) ?? now.addingTimeInterval(Self.refreshInterval)
        BackgroundRefresh.schedule(identifier: Self.refreshTaskID, notBefore: date)
        #endif
    }

    /// An hour before the next reminder that is at least an hour away, or `nil` when it is off.
    private func refreshBeforeReminder(now: Date) -> Date? {
        let settings = reminder.settings
        guard settings.isOn else {
            return nil
        }
        let reminder = settings.nextFire(after: now.addingTimeInterval(Self.refreshLead))
        return reminder?.addingTimeInterval(-Self.refreshLead)
    }

    /// The background refresh: Today from the api with the device token, kept like a foreground
    /// load. Signed out, it clears instead.
    func refreshInBackground(configuration: AppConfiguration, credentials: CredentialStore) async {
        guard credentials.load() != nil else {
            await clear()
            return
        }
        let client = StashClient(
            baseURL: configuration.apiBaseURL,
            token: { credentials.load()?.token }
        )
        let loader = TodayLoader(service: StashDigestService(client: client))
        do {
            let now = Date()
            let finished = cached()?.finished(carriedTo: now) ?? 0
            let today = try await loader.load(now: now, finished: finished)
            await publish(today)
        } catch {
            // Offline or a revoked token: keep the last snapshot and try again later. The app
            // finds a revoked token itself when it next opens.
            scheduleRefresh()
        }
    }
}
