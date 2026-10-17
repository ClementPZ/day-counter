import Foundation

/// Every day computation goes through here, always on calendar days, never on seconds.
enum DayMath {
    /// Calendar days from `a` to `b`, negative when `b` is before `a`.
    static func daysBetween(_ a: Date, _ b: Date, calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: a), to: calendar.startOfDay(for: b)).day ?? 0
    }

    /// The number shown for a counter on a given day. Never negative.
    static func days(_ counter: Counter, now: Date) -> Int {
        switch counter.mode {
        case .countdown:
            return max(0, daysBetween(now, counter.date))
        case .countUp:
            let elapsed = daysBetween(counter.date, now)
            guard elapsed >= 0 else { return 0 }
            return elapsed + (counter.countTodayAsDayOne ? 1 : 0)
        }
    }

    /// A countdown at 0, on its day and after, shows a sun instead of the number and its unit.
    static func showsSun(_ counter: Counter, now: Date) -> Bool {
        counter.mode == .countdown && days(counter, now: now) == 0
    }

    /// Ring fill between 0 and 1, nil when the ring is static (count up without milestone).
    static func progress(_ counter: Counter, now: Date) -> Double? {
        switch counter.mode {
        case .countdown:
            let total = daysBetween(counter.createdAt, counter.date)
            guard total > 0 else { return 1 }
            let elapsed = daysBetween(counter.createdAt, now)
            return min(1, max(0, Double(elapsed) / Double(total)))
        case .countUp:
            guard let every = counter.milestoneEvery, every > 0 else { return nil }
            let d = days(counter, now: now)
            guard d > 0 else { return 0 }
            let into = d % every
            return into == 0 ? 1 : Double(into) / Double(every)
        }
    }

    /// Next milestone value, or today's when it lands today. Nil without milestone.
    static func nextMilestone(_ counter: Counter, now: Date) -> Int? {
        guard counter.mode == .countUp, let every = counter.milestoneEvery, every > 0 else { return nil }
        let d = days(counter, now: now)
        if d > 0 && d % every == 0 { return d }
        return (d / every + 1) * every
    }

    /// The calendar day on which a count up shows `value`.
    static func day(showing value: Int, for counter: Counter, calendar: Calendar = .current) -> Date? {
        let offset = value - (counter.countTodayAsDayOne ? 1 : 0)
        return calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: counter.date))
    }

    /// The word under the number. A plural variation, not a ternary: French
    /// reads 0 as singular ("0 jour"), English does not. Xcode refuses a plural
    /// variation that leaves the number out, so the catalog holds "0 days" and
    /// the number is cut off here. Both shipped languages put it first.
    static func unit(_ n: Int) -> String {
        String(localized: "unit-\(n)").drop { $0.isNumber || $0.isWhitespace }.description
    }

    /// "Tuesday, 10 November", with the year only when it is not the current one.
    static func longDate(_ date: Date, now: Date) -> String {
        let cal = Calendar.current
        if cal.component(.year, from: date) == cal.component(.year, from: now) {
            return date.formatted(.dateTime.weekday(.wide).day().month(.wide))
        }
        return date.formatted(.dateTime.weekday(.wide).day().month(.wide).year())
    }

    /// "6 September", with the year only when it is not the current one.
    static func shortDate(_ date: Date, now: Date) -> String {
        let cal = Calendar.current
        if cal.component(.year, from: date) == cal.component(.year, from: now) {
            return date.formatted(.dateTime.day().month(.wide))
        }
        return date.formatted(.dateTime.day().month(.wide).year())
    }
}
