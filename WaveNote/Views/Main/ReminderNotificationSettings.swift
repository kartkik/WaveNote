import SwiftUI

struct ReminderNotificationSettings: View {
    var allowsRequest = true
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @State private var isRequesting = false
    @State private var errorMessage: String?
    private let reminders = ReminderService.shared

    var body: some View {
        Section {
            LabeledContent("Notification Access", value: reminders.access?.label ?? "Checking…")
            if reminders.access == .undetermined && allowsRequest {
                Button("Enable Notifications") {
                    isRequesting = true
                    errorMessage = nil
                    Task {
                        defer { isRequesting = false }
                        do { try await reminders.requestAccess() }
                        catch { errorMessage = error.localizedDescription }
                    }
                }
                .disabled(isRequesting)
            }
            if reminders.access == .undetermined && !allowsRequest {
                Text("Saving this reminder asks iOS for notification access.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if reminders.access == .denied || reminders.access == .quiet {
                Button("Open iOS Notification Settings") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                }
            }
            if let errorMessage { Text(errorMessage).font(.footnote).foregroundStyle(.secondary) }
        } header: {
            Text("Reminder Notifications")
        } footer: {
            Text("VoicePad uses local notifications to alert you when a reminder is due.")
        }
        .task(id: scenePhase) {
            if scenePhase == .active { await reminders.refreshAccess() }
        }
    }
}
