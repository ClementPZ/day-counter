import Foundation
import UserNotifications
import os

/// Local notifications at 9am: a countdown reaching 0, and each count up milestone.
enum NotificationScheduler {
    private static let center = UNUserNotificationCenter.current()
    private static let log = Logger(subsystem: "com.clementpz.days", category: "notifications")
    private static let hour = 9
    /// iOS keeps 64 pending requests per app, stay under it.
    private static let limit = 60
    private static let milestonesAhead = 5

    static func requestAuthorizationIfNeeded() async {
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .notDetermined else { return }
        do {
            _ = try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            log.error("Notification authorization failed: \(error.localizedDescription)")
        }
    }

    static func reschedule(_ counters: [Counter], now: Date = .now) {
        center.removeAllPendingNotificationRequests()
        var requests: [(Date, UNNotificationRequest)] = []

        for counter in counters {
            switch counter.mode {
            case .countdown:
                guard let fire = atHour(counter.date), fire > now else { continue }
                requests.append((fire, request(
                    id: "\(counter.id)-zero",
                    title: String(localized: "Today's the day"),
                    body: String(localized: "\(counter.title) is here. The countdown hit zero."),
                    fire: fire
                )))
            case .countUp:
                guard let every = counter.milestoneEvery, every > 0 else { continue }
                var value = DayMath.nextMilestone(counter, now: now) ?? every
                var added = 0
                while added < milestonesAhead {
                    if let day = DayMath.day(showing: value, for: counter),
                       let fire = atHour(day), fire > now {
                        requests.append((fire, request(
                            id: "\(counter.id)-\(value)",
                            title: String(localized: "\(value) days"),
                            body: String(localized: "\(counter.title). \(value) days and counting."),
                            fire: fire
                        )))
                        added += 1
                    }
                    value += every
                }
            }
        }

        for (_, request) in requests.sorted(by: { $0.0 < $1.0 }).prefix(limit) {
            center.add(request) { error in
                if let error { log.error("Notification not scheduled: \(error.localizedDescription)") }
            }
        }
    }

    private static func atHour(_ day: Date) -> Date? {
        let cal = Calendar.current
        return cal.date(bySettingHour: hour, minute: 0, second: 0, of: cal.startOfDay(for: day))
    }

    private static func request(id: String, title: String, body: String, fire: Date) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        return UNNotificationRequest(identifier: id, content: content, trigger: trigger)
    }
}
