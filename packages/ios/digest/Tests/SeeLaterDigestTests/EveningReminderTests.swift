import Foundation
import SeeLaterPlatform
import Testing

@testable import SeeLaterDigest

@Suite("EveningReminder")
struct EveningReminderTests {
    static let today = SampleDigestService.today

    @Test func itIsOffAt19ByDefault() {
        let settings = ReminderSettings()
        #expect(!settings.isOn)
        #expect(settings.hour == 19)
        #expect(settings.minute == 0)
    }

    @Test func theTextCountsTheLinksAndTheirTime() throws {
        let settings = ReminderSettings(isOn: true)
        let notification = try #require(EveningReminder.notification(settings, Self.today))
        #expect(notification.title == "3 links are waiting")
        #expect(notification.body.hasPrefix("About \(Self.today.minutes) minutes of reading"))
        #expect(notification.hour == 19)
        #expect(notification.userInfo[EveningReminder.opensKey] == EveningReminder.opensToday)
    }

    @Test func nothingWaitingSchedulesNothing() async {
        let notifications = RecordingNotifications(permission: .allowed)
        let reminder = EveningReminder(notifications: notifications)
        let empty = Today(picks: [], newSinceYesterday: 0, takenAt: Date())
        await reminder.update(settings: ReminderSettings(isOn: true), today: empty)
        #expect(await notifications.pending.isEmpty)
    }

    @Test func offCancelsThePendingOne() async {
        let notifications = RecordingNotifications(permission: .allowed)
        let reminder = EveningReminder(notifications: notifications)
        await reminder.update(settings: ReminderSettings(isOn: true), today: Self.today)
        #expect(await notifications.pending.count == 1)
        await reminder.update(settings: ReminderSettings(isOn: false), today: Self.today)
        #expect(await notifications.pending.isEmpty)
    }

    @Test func nextFireIsTodayOrTomorrow() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        let settings = ReminderSettings(isOn: true, hour: 19, minute: 0)
        let morning = try #require(
            calendar.date(from: DateComponents(year: 2026, month: 12, day: 13, hour: 9))
        )
        let night = try #require(
            calendar.date(from: DateComponents(year: 2026, month: 12, day: 13, hour: 21))
        )
        let todayAt19 = calendar.date(from: DateComponents(year: 2026, month: 12, day: 13, hour: 19))
        let tomorrowAt19 = calendar.date(
            from: DateComponents(year: 2026, month: 12, day: 14, hour: 19)
        )
        #expect(settings.nextFire(after: morning, calendar: calendar) == todayAt19)
        #expect(settings.nextFire(after: night, calendar: calendar) == tomorrowAt19)
    }
}

@MainActor
@Suite("ReminderModel")
struct ReminderModelTests {
    @Test func turningItOnAsksOnceAndSchedules() async {
        let notifications = RecordingNotifications(permission: .notAsked, answer: .allowed)
        let model = ReminderModel(
            notifications: notifications,
            directory: nil,
            latestToday: { SampleDigestService.today }
        )
        #expect(await notifications.timesAsked == 0)
        await model.setOn(true)
        #expect(await notifications.timesAsked == 1)
        #expect(await notifications.pending[EveningReminder.notificationID] != nil)
        #expect(!model.isBlocked)
    }

    @Test func aDeclinedPromptSaysSo() async {
        let notifications = RecordingNotifications(permission: .notAsked, answer: .denied)
        let model = ReminderModel(
            notifications: notifications,
            directory: nil,
            latestToday: { SampleDigestService.today }
        )
        await model.setOn(true)
        #expect(model.isBlocked)
        #expect(await notifications.pending.isEmpty)
    }

    @Test func aNewTimeMovesTheReminder() async throws {
        let notifications = RecordingNotifications(permission: .allowed)
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "reminder-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = ReminderModel(
            notifications: notifications,
            directory: directory,
            latestToday: { SampleDigestService.today }
        )
        await model.setOn(true)
        let half = try #require(
            Calendar.current.date(bySettingHour: 20, minute: 30, second: 0, of: Date())
        )
        await model.setTime(half)
        let pending = await notifications.pending[EveningReminder.notificationID]
        #expect(pending?.hour == 20)
        #expect(pending?.minute == 30)
        #expect(ReminderSettings.load(from: directory) == model.settings)
    }
}

@Suite("TodayLink")
struct TodayLinkTests {
    @Test func aLinkGoesThereAndBack() throws {
        let page = try #require(URL(string: "https://example.com/a?b=c&d=e"))
        let link = TodayLink.open(id: .init("link-1"), url: page)
        #expect(TodayLink(url: link.url) == link)
        #expect(TodayLink(url: TodayLink.today.url) == .today)
    }

    @Test func otherURLsAreNotOurs() throws {
        let web = try #require(URL(string: "https://example.com/today"))
        #expect(TodayLink(url: web) == nil)
        let script = try #require(URL(string: "seelater://today?id=x&url=javascript:alert(1)"))
        #expect(TodayLink(url: script) == .today)
    }
}
