import Foundation
import SeeLaterAPI
import SeeLaterAuth
import SeeLaterDigest
import SeeLaterPlatform

@MainActor
final class TodayWiring {
    static var refreshTaskID: String {
        "\(Bundle.main.bundleIdentifier ?? "link.seelater.ios").today-refresh"
    }
    static let refreshLead: TimeInterval = 60 * 60
    static let refreshInterval: TimeInterval = 4 * 60 * 60

    let directory: URL?
    let notifications: any LocalNotifying
    let reminder: ReminderModel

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

    var covers: TodayCovers? {
        directory.map(TodayCovers.init(directory:))
    }

    func cached() -> Today? {
        store?.load()
    }

    func publish(_ today: Today) async {
        try? store?.save(today)
        WidgetTimelines.reloadAll()
        await EveningReminder(notifications: notifications)
            .update(settings: reminder.settings, today: today)
        scheduleRefresh()
        await covers?.refresh(for: today.picks) { url in
            await ImageThumbnails.fetch(url, maxPixelSize: TodayCovers.maxPixelSize)
        }
        WidgetTimelines.reloadAll()
    }

    func clear() async {
        store?.clear()
        covers?.clear()
        WidgetTimelines.reloadAll()
        await EveningReminder(notifications: notifications).cancel()
    }

    func scheduleRefresh(now: Date = Date()) {
        #if os(iOS)
        let date = refreshBeforeReminder(now: now) ?? now.addingTimeInterval(Self.refreshInterval)
        BackgroundRefresh.schedule(identifier: Self.refreshTaskID, notBefore: date)
        #endif
    }

    private func refreshBeforeReminder(now: Date) -> Date? {
        let settings = reminder.settings
        guard settings.isOn else {
            return nil
        }
        let reminder = settings.nextFire(after: now.addingTimeInterval(Self.refreshLead))
        return reminder?.addingTimeInterval(-Self.refreshLead)
    }

    func refreshInBackground(configuration: AppConfiguration, credentials: CredentialStore) async {
        guard credentials.load() != nil else {
            await clear()
            return
        }
        let client = SeeLaterClient(
            baseURL: configuration.apiBaseURL,
            token: { credentials.load()?.token }
        )
        let loader = TodayLoader(service: SeeLaterDigestService(client: client))
        do {
            let now = Date()
            let finished = cached()?.finished(carriedTo: now) ?? 0
            let today = try await loader.load(now: now, finished: finished)
            await publish(today)
        } catch {
            scheduleRefresh()
        }
    }
}
