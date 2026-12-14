import Foundation
import PioPioCore
import UserNotifications

/// Local notifications: a timed session ended (with actions to extend it), or the battery rule
/// stopped a session.
@MainActor
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    /// Called with a duration when the user picks an "extend" action.
    var onExtend: ((TimeInterval) -> Void)?

    private static let category = "SESSION_ENDED"
    nonisolated private static let extendPrefix = "extend."
    private static let extensions: [TimeInterval] = [15 * 60, 3600]

    /// Notifications need a real app bundle; `swift run` has none.
    private var center: UNUserNotificationCenter? {
        Bundle.main.bundleIdentifier == nil ? nil : .current()
    }

    func setUp() {
        guard let center else { return }
        center.delegate = self
        let actions = Self.extensions.map { seconds in
            UNNotificationAction(
                identifier: Self.extendPrefix + String(Int(seconds)),
                title: String(localized: "Keep awake \(DurationText.short(seconds)) more"))
        }
        center.setNotificationCategories([
            UNNotificationCategory(identifier: Self.category, actions: actions, intentIdentifiers: [])
        ])
    }

    /// Asks once; macOS remembers the answer.
    func requestAuthorization() {
        center?.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func sessionEnded() {
        post(title: String(localized: "Your Mac can sleep again"),
             body: String(localized: "The PíoPío session has ended."),
             category: Self.category)
    }

    func stoppedByBattery(_ reason: BatteryStopReason) {
        let body: String
        switch reason {
        case .onBattery:
            body = String(localized: "Your Mac switched to battery power.")
        case .lowBattery(let level):
            body = String(localized: "The battery is at \(level.formatted(.percent)).")
        }
        // No category here: a battery stop must not offer "keep awake more" actions that
        // would restart the session and defeat the rule that just stopped it.
        post(title: String(localized: "PíoPío stopped"), body: body, category: nil)
    }

    private func post(title: String, body: String, category: String?) {
        guard let center else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        if let category { content.categoryIdentifier = category }
        content.sound = .default
        center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }

    // MARK: UNUserNotificationCenterDelegate

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions {
        [.banner, .sound]   // a menu bar app is never "in the background" for this purpose
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse) async {
        let action = response.actionIdentifier
        guard action.hasPrefix(Self.extendPrefix),
              let seconds = TimeInterval(action.dropFirst(Self.extendPrefix.count)) else { return }
        await MainActor.run { onExtend?(seconds) }
    }
}
