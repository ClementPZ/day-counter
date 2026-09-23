import Foundation
import os

/// Counters shared between the app and the widget, as JSON in the App Group defaults.
enum SharedStorage {
    static let appGroup = "group.com.clementpz.days"
    private static let key = "counters.v1"
    private static let log = Logger(subsystem: "com.clementpz.days", category: "storage")

    private static var defaults: UserDefaults {
        guard let d = UserDefaults(suiteName: appGroup) else {
            log.fault("App Group defaults unavailable, falling back to standard")
            return .standard
        }
        return d
    }

    static func load() -> [Counter] {
        guard let data = defaults.data(forKey: key) else { return [] }
        do {
            return try JSONDecoder().decode([Counter].self, from: data)
        } catch {
            // Keep the unreadable payload aside so a later save never destroys it.
            log.fault("Counters unreadable: \(error.localizedDescription)")
            defaults.set(data, forKey: key + ".unreadable")
            return []
        }
    }

    static func save(_ counters: [Counter]) {
        do {
            defaults.set(try JSONEncoder().encode(counters), forKey: key)
        } catch {
            log.fault("Counters not saved: \(error.localizedDescription)")
        }
    }
}
