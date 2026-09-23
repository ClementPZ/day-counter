import SwiftUI

struct DetailView: View {
    let id: UUID
    @Environment(CounterStore.self) private var store
    @Environment(\.today) private var today
    @Environment(\.dismiss) private var dismiss
    @State private var editing: Counter?

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            if let counter = store.counter(id: id) {
                content(counter)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $editing) { EditSheet(counter: $0) }
        .onChange(of: store.counter(id: id) == nil) { _, deleted in
            if deleted { dismiss() }
        }
    }

    private func content(_ counter: Counter) -> some View {
        let n = DayMath.days(counter, now: today)
        let lines = captionLines(counter, days: n)
        return VStack(spacing: 0) {
            TopBar(title: counter.title, size: 13, tracking: 0.24) {
                IconButton(systemName: "chevron.left") { dismiss() }
                    .accessibilityLabel("Back")
            } trailing: {
                IconButton(systemName: "pencil") { editing = counter }
                    .accessibilityLabel("Edit")
            }
            ZStack {
                Ring(progress: DayMath.progress(counter, now: today), lineWidth: 3, dotSize: 6)
                VStack(spacing: 2) {
                    Text("\(n)")
                        .font(Theme.numeral(124))
                        .tracking(-3.7)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.4)
                        .padding(.horizontal, 36)
                    Text(DayMath.unit(n))
                        .font(.system(size: 15))
                        .tracking(0.6)
                        .foregroundStyle(Theme.muted)
                }
            }
            .frame(width: 320, height: 320)
            .padding(.top, 107)
            .accessibilityElement(children: .combine)
            VStack(spacing: 8) {
                Text(lines.primary)
                    .font(.system(size: 17))
                    .foregroundStyle(.white)
                Text(lines.secondary)
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.muted)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 24)
            .padding(.top, 46)
            Spacer()
        }
    }

    private func captionLines(_ c: Counter, days n: Int) -> (primary: String, secondary: String) {
        let date = DayMath.longDate(c.date, now: today)
        switch c.mode {
        case .countdown:
            let remaining = DayMath.daysBetween(today, c.date)
            if remaining < 0 { return ("Passed on \(date)", "Edit to set a new date") }
            if remaining == 0 { return ("Today is the day", date) }
            if DayMath.daysBetween(c.createdAt, today) <= 0 { return ("Until \(date)", "Started today") }
            let pct = Int(((DayMath.progress(c, now: today) ?? 0) * 100).rounded())
            return ("Until \(date)", "Started \(DayMath.shortDate(c.createdAt, now: today)) · \(pct)% of the way")
        case .countUp:
            if DayMath.daysBetween(c.date, today) < 0 { return ("Starts \(date)", "Counting begins that day") }
            guard let next = DayMath.nextMilestone(c, now: today) else {
                return ("Since \(date)", "No milestone set")
            }
            if next == n && n > 0 { return ("Since \(date)", "\(n) days today, milestone reached") }
            let left = next - n
            return ("Since \(date)", "\(left) \(left == 1 ? "day" : "days") to your \(next)-day milestone")
        }
    }
}
