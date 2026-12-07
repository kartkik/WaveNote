import Foundation
import UserNotifications

@Observable
final class ReminderService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ReminderService()

    enum Access: Equatable {
        case undetermined, denied, quiet, enabled

        var label: String {
            switch self {
            case .undetermined: "Not Requested"
            case .denied: "Off"
            case .quiet: "Quiet Delivery"
            case .enabled: "On"
            }
        }
    }

    private let center = UNUserNotificationCenter.current()
    private(set) var access: Access?

    private override init() {
        super.init()
        center.delegate = self
    }

    @discardableResult
    func refreshAccess() async -> Access {
        let settings = await center.notificationSettings()
        let current: Access
        switch settings.authorizationStatus {
        case .notDetermined: current = .undetermined
        case .denied: current = .denied
        case .provisional, .ephemeral: current = .quiet
        case .authorized: current = settings.alertSetting == .enabled ? .enabled : .quiet
        @unknown default: current = .denied
        }
        access = current
        return current
    }

    func requestAccess() async throws {
        let current = await refreshAccess()
        if current == .undetermined {
            _ = try await center.requestAuthorization(options: [.alert, .sound])
        }
        let updated = await refreshAccess()
        guard updated == .enabled || updated == .quiet else { throw ReminderError.permissionDenied }
    }

    func schedule(id: UUID, date: Date) async throws {
        guard date > .now else { throw ReminderError.pastDate }
        try await requestAccess()
        let interval = date.timeIntervalSinceNow
        guard interval > 0 else { throw ReminderError.pastDate }

        let content = UNMutableNotificationContent()
        content.title = "VoicePad Reminder"
        content.body = "You have a note to revisit."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, interval), repeats: false)
        try await center.add(UNNotificationRequest(identifier: id.uuidString, content: content, trigger: trigger))
    }

    func cancel(id: UUID) {
        center.removePendingNotificationRequests(withIdentifiers: [id.uuidString])
        center.removeDeliveredNotifications(withIdentifiers: [id.uuidString])
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                             willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    private enum ReminderError: LocalizedError {
        case permissionDenied, pastDate

        var errorDescription: String? {
            switch self {
            case .permissionDenied: "Allow VoicePad notifications in iOS Settings to receive reminders."
            case .pastDate: "Choose a reminder time in the future."
            }
        }
    }
}
