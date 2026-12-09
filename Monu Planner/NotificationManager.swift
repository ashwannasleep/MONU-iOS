import SwiftUI
import UserNotifications

/// Notification permission. The reminders themselves are scheduled where
/// they belong: the daily one in `MONUStore`, weekly and monthly in
/// `MONURhythm`.
class NotificationManager: ObservableObject {
    static let shared = NotificationManager()

    @Published var isAuthorized = false

    /// Repeating reminders scheduled by MONU 1.x. They stay on a device
    /// after an update until removed, and would double up with the
    /// current reminders.
    private static let legacyIdentifiers = [
        "daily_reminder", "habit_reminder", "weekly_progress",
        "goal_reminder", "mindfulness_reminder",
    ]

    private init() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: Self.legacyIdentifiers)
        center.setNotificationCategories([])
        UserDefaults.standard.removeObject(forKey: "notification_settings")
        checkAuthorizationStatus()
    }

    func requestAuthorization() async -> Bool {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(
                options: [.alert, .badge, .sound]
            )
            await MainActor.run {
                self.isAuthorized = granted
            }
            return granted
        } catch {
            print("Notification authorization failed: \(error)")
            return false
        }
    }

    func checkAuthorizationStatus() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                self.isAuthorized = settings.authorizationStatus == .authorized
            }
        }
    }
}
