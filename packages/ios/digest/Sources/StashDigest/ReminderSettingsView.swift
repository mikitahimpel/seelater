import StashPlatform
import SwiftUI

/// The evening reminder on the Account screen: a switch, and the time once it is on. Turning it
/// on asks for notification permission; when notifications are off in Settings it says so and
/// offers the way there.
public struct ReminderSettingsView: View {
    let model: ReminderModel

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    public init(model: ReminderModel) {
        self.model = model
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: "bell")
                    .font(.title3)
                    .frame(width: 28)
                    .accessibilityHidden(true)
                Toggle(isOn: isOn) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Evening reminder")
                            .font(.headline)
                        Text(detail)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityIdentifier("reminder-toggle")
            }
            if model.settings.isOn, !model.isBlocked {
                DatePicker("Time", selection: time, displayedComponents: .hourAndMinute)
                    .padding(.leading, 40)
                    .accessibilityIdentifier("reminder-time")
            }
            if model.isBlocked, let settingsURL = SystemSettings.appURL {
                Button("Open Settings") {
                    openURL(settingsURL)
                }
                .buttonStyle(.bordered)
                .padding(.leading, 40)
            }
        }
        .animation(.default, value: model.settings.isOn)
        .sensoryFeedback(.selection, trigger: model.settings.isOn)
        .task(id: scenePhase) {
            guard scenePhase == .active else {
                return
            }
            await model.checkPermission()
        }
    }

    private var detail: String {
        if model.isBlocked {
            return "Notifications are off for SeeLater in Settings."
        }
        return "A note in the evening when links wait for you."
    }

    private var isOn: Binding<Bool> {
        Binding(
            get: { model.settings.isOn },
            set: { isOn in
                Task { await model.setOn(isOn) }
            }
        )
    }

    private var time: Binding<Date> {
        Binding(
            get: { model.time },
            set: { date in
                Task { await model.setTime(date) }
            }
        )
    }
}

#Preview("Reminder") {
    ReminderSettingsView(
        model: ReminderModel(
            notifications: RecordingNotifications(),
            directory: nil,
            latestToday: { SampleDigestService.today }
        )
    )
    .padding()
}
