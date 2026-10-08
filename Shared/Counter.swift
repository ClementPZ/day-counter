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

/// How a counter relates to iCloud sharing. `local` never leaves the phone.
enum ShareRole: String, Codable {
    case local
    /// Shared with guests from this account.
    case owner
    /// Someone else's counter, shared with this account.
    case guest
}

/// One line of a counter's checklist.
struct NoteLine: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var text: String
    var done: Bool = false
    /// Position among the lines of a shared counter, nil while the counter is local.
    var order: Double? = nil
}

/// One counter. Stores a date, never a number: the number is computed at display time.
struct Counter: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var title: String
    /// Target date for a countdown, start date for a count up.
    var date: Date
    var mode: CounterMode
    /// Count up only: the start day counts as day 1 instead of day 0.
    var countTodayAsDayOne: Bool = false
    /// Count up only: a milestone every N days, nil when off.
    var milestoneEvery: Int? = nil
    /// Start of the countdown progress ring.
    var createdAt: Date = Date()
    /// Checklist shown under the ring on the detail screen, app only.
    var notes: [NoteLine] = []
    /// Kept at the top of the Home list, whatever the sort.
    var pinned: Bool = false
    /// Out of the way, at the bottom of Home, silent. Kept on this phone, like the pin.
    var archived: Bool = false
    var role: ShareRole = .local
    /// Owner only: people invited or joined, shown as "n / 5".
    var guestCount: Int = 0

    init(id: UUID = UUID(), title: String, date: Date, mode: CounterMode,
         countTodayAsDayOne: Bool = false, milestoneEvery: Int? = nil, createdAt: Date = Date(),
         notes: [NoteLine] = [], pinned: Bool = false, archived: Bool = false,
         role: ShareRole = .local, guestCount: Int = 0) {
        self.id = id
        self.title = title
        self.date = date
        self.mode = mode
        self.countTodayAsDayOne = countTodayAsDayOne
        self.milestoneEvery = milestoneEvery
        self.createdAt = createdAt
        self.notes = notes
        self.pinned = pinned
        self.archived = archived
        self.role = role
        self.guestCount = guestCount
    }

    // Tolerant decoding, so a field added later never wipes stored counters.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        date = try c.decode(Date.self, forKey: .date)
        mode = try c.decode(CounterMode.self, forKey: .mode)
        countTodayAsDayOne = try c.decodeIfPresent(Bool.self, forKey: .countTodayAsDayOne) ?? false
        milestoneEvery = try c.decodeIfPresent(Int.self, forKey: .milestoneEvery)
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? date
        notes = try c.decodeIfPresent([NoteLine].self, forKey: .notes) ?? []
        pinned = try c.decodeIfPresent(Bool.self, forKey: .pinned) ?? false
        archived = try c.decodeIfPresent(Bool.self, forKey: .archived) ?? false
        role = try c.decodeIfPresent(ShareRole.self, forKey: .role) ?? .local
        guestCount = try c.decodeIfPresent(Int.self, forKey: .guestCount) ?? 0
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
