import Foundation

enum CounterMode: String, Codable, CaseIterable {
    case countdown
    case countUp

    var label: String {
        switch self {
        case .countdown: String(localized: "Countdown")
        case .countUp: String(localized: "Count up")
        }
    }
}

/// How a counter's notes are shown. One list of lines for both, only the box differs.
enum NotesMode: String, Codable, CaseIterable {
    case checklist
    case text

    var label: String {
        switch self {
        case .checklist: String(localized: "Checklist")
        case .text: String(localized: "Free text")
        }
    }
}

/// One line of a counter's notes. `done` is kept in free text mode too, so
/// switching back to checklist brings the ticks back.
struct NoteLine: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var text: String
    var done: Bool = false
}

/// One counter. Stores a date, never a number: the number is computed at display time.
struct Counter: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var title: String
    /// Target date for a countdown, start date for a count up.
    var date: Date
    var mode: CounterMode
    var showTitle: Bool = true
    /// Count up only: the start day counts as day 1 instead of day 0.
    var countTodayAsDayOne: Bool = false
    /// Count up only: a milestone every N days, nil when off.
    var milestoneEvery: Int? = nil
    /// Start of the countdown progress ring.
    var createdAt: Date = Date()
    /// Notes page, app only. Nil until the user picks a mode.
    var notesMode: NotesMode? = nil
    var notes: [NoteLine] = []

    init(id: UUID = UUID(), title: String, date: Date, mode: CounterMode, showTitle: Bool = true,
         countTodayAsDayOne: Bool = false, milestoneEvery: Int? = nil, createdAt: Date = Date(),
         notesMode: NotesMode? = nil, notes: [NoteLine] = []) {
        self.id = id
        self.title = title
        self.date = date
        self.mode = mode
        self.showTitle = showTitle
        self.countTodayAsDayOne = countTodayAsDayOne
        self.milestoneEvery = milestoneEvery
        self.createdAt = createdAt
        self.notesMode = notesMode
        self.notes = notes
    }

    // Tolerant decoding, so a field added later never wipes stored counters.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        date = try c.decode(Date.self, forKey: .date)
        mode = try c.decode(CounterMode.self, forKey: .mode)
        showTitle = try c.decodeIfPresent(Bool.self, forKey: .showTitle) ?? true
        countTodayAsDayOne = try c.decodeIfPresent(Bool.self, forKey: .countTodayAsDayOne) ?? false
        milestoneEvery = try c.decodeIfPresent(Int.self, forKey: .milestoneEvery)
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? date
        notesMode = try c.decodeIfPresent(NotesMode.self, forKey: .notesMode)
        notes = try c.decodeIfPresent([NoteLine].self, forKey: .notes) ?? []
    }
}

extension Counter {
    static var sample: Counter {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        return Counter(
            title: String(localized: "Lisbon trip"),
            date: cal.date(byAdding: .day, value: 47, to: today)!,
            mode: .countdown,
            createdAt: cal.date(byAdding: .day, value: -18, to: today)!
        )
    }
}
