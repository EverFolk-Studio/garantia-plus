import Foundation
import UserNotifications

@MainActor
final class NotificationService: NotificationScheduling {
    // `nonisolated` para que la clase pueda convertirse en `Sendable`
    // (sin propiedades almacenadas) y conformarse a `NotificationScheduling`.
    nonisolated private var center: UNUserNotificationCenter { UNUserNotificationCenter.current() }

    /// Requests authorization for local notifications.
    /// - Returns: `true` if authorized or already authorized, `false` if denied.
    func requestAuthorization() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied, .notDetermined:
            // Request full authorization
            do {
                let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
                return granted
            } catch {
                return false
            }
        @unknown default:
            return false
        }
    }

    /// Returns the current authorization status.
    /// - Returns: The current `UNAuthorizationStatus`.
    func authorizationStatus() async -> UNAuthorizationStatus {
        let settings = await center.notificationSettings()
        return settings.authorizationStatus
    }

    /// Schedules a local reminder notification at 09:00 `daysBefore` days before `expirationDate`.
    /// If the trigger date is in the past, no notification is scheduled.
    /// Cancels any previous request for the same `id.uuidString`.
    /// - Parameters:
    ///   - id: Unique identifier for the reminder.
    ///   - productName: Name of the product.
    ///   - storeName: Store where the product was purchased.
    ///   - expirationDate: The warranty expiration date.
    ///   - daysBefore: Number of days before expiration to schedule the notification.
    func scheduleReminder(
        id: UUID,
        productName: String,
        storeName: String,
        expirationDate: Date,
        daysBefore: Int
    ) async {
        // Cancel any previous reminder for this ID
        cancelReminder(id: id)

        // Calculate trigger date: daysBefore days before expirationDate at 09:00
        let triggerDate = Calendar.current.date(
            byAdding: .day,
            value: -daysBefore,
            to: expirationDate
        ) ?? expirationDate

        // Set time to 09:00 on the trigger date
        let calendar = Calendar.current
        let triggerComponents = calendar.dateComponents([.year, .month, .day], from: triggerDate)
        var nineAmComponents = calendar.dateComponents([.hour, .minute, .second], from: Date())
        nineAmComponents.year = triggerComponents.year
        nineAmComponents.month = triggerComponents.month
        nineAmComponents.day = triggerComponents.day
        nineAmComponents.hour = 9
        nineAmComponents.minute = 0
        nineAmComponents.second = 0

        guard let nineAm = calendar.date(from: nineAmComponents) else { return }

        // If the trigger is in the past, don't schedule
        let now = Date()
        if nineAm <= now { return }

        let content = UNMutableNotificationContent()
        content.title = "Recordatorio de garantía"
        content.body = "El producto \"\(productName)\" de \"\(storeName)\" vence pronto (en \(daysBefore) días)."
        content.sound = .default
        content.categoryIdentifier = "GARANTIA_PLUS_REMINDER"

        // Configure the trigger for the exact date/time
        let trigger = UNCalendarNotificationTrigger(
            dateMatching: calendar.dateComponents(
                [.year, .month, .day, .hour, .minute],
                from: nineAm
            ),
            repeats: false
        )

        let request = UNNotificationRequest(
            identifier: id.uuidString,
            content: content,
            trigger: trigger
        )

        try? await center.add(request)
    }

    /// Cancels a specific scheduled reminder by its ID.
    /// - Parameter id: The UUID identifier of the reminder to cancel.
    nonisolated func cancelReminder(id: UUID) {
        center.removePendingNotificationRequests(withIdentifiers: [id.uuidString])
    }

    /// Cancels all scheduled reminders.
    nonisolated func cancelAllReminders() {
        center.removeAllPendingNotificationRequests()
    }
}