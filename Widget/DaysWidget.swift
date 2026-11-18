import SwiftUI
import WidgetKit

struct DayEntry: TimelineEntry {
    let date: Date
    let counter: Counter?
}

struct Provider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> DayEntry {
        DayEntry(date: .now, counter: .sample)
    }

    func snapshot(for configuration: SelectCounterIntent, in context: Context) async -> DayEntry {
        DayEntry(date: .now, counter: resolve(configuration) ?? .sample)
    }

    /// One entry now, then one per midnight for a week, so the number stays right
    /// even when the system reloads late.
    func timeline(for configuration: SelectCounterIntent, in context: Context) async -> Timeline<DayEntry> {
        let counter = resolve(configuration)
        let cal = Calendar.current
        let now = Date()
        var entries = [DayEntry(date: now, counter: counter)]
        var day = cal.startOfDay(for: now)
        for _ in 0..<7 {
            guard let next = cal.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
            entries.append(DayEntry(date: day, counter: counter))
        }
        return Timeline(entries: entries, policy: .atEnd)
    }

    /// The configured counter, or the first one that is not archived when none is set or it was deleted.
    private func resolve(_ configuration: SelectCounterIntent) -> Counter? {
        let all = SharedStorage.load()
        if let id = configuration.counter?.id, let match = all.first(where: { $0.id == id }) {
            return match
        }
        return all.first { !$0.archived } ?? all.first
    }
}

struct DaysWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DayEntry

    var body: some View {
        Group {
            if let counter = entry.counter {
                switch family {
                case .accessoryCircular: lock(counter)
                default: small(counter)
                }
            } else {
                empty
            }
        }
        .widgetURL(entry.counter.map { URL(string: "days://counter/\($0.id.uuidString)")! })
    }

    private func small(_ counter: Counter) -> some View {
        let n = DayMath.days(counter, now: entry.date)
        let progress = DayMath.progress(counter, now: entry.date)
        return GeometryReader { geo in
            let ring = max(0, geo.size.height - 22)
            VStack(alignment: .leading, spacing: 8) {
                Caption(counter.title, size: 10, tracking: 0.16)
                    .minimumScaleFactor(0.75)
                ringNumber(n, sun: DayMath.showsSun(counter, now: entry.date), progress: progress, side: ring, ratio: 0.41)
                    .frame(maxWidth: .infinity)
            }
        }
        // A plain fill, the system rounds it. A stroke on ContainerRelativeShape falls back to
        // a square outline while the widget is being edited.
        .containerBackground(Theme.surface, for: .widget)
    }

    private func ringNumber(_ n: Int, sun: Bool, progress: Double?, side: CGFloat, ratio: CGFloat) -> some View {
        ZStack {
            Ring(progress: progress, lineWidth: 3, dotSize: 6)
            if sun {
                Text(verbatim: "☀️")
                    .font(.system(size: side * ratio * 0.7))
            } else {
                Text("\(n)")
                    .font(Theme.numeral(side * ratio))
                    .tracking(-side * ratio * 0.03)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .padding(.horizontal, side * 0.14)
            }
        }
        .frame(width: side, height: side)
    }

    private func lock(_ counter: Counter) -> some View {
        let n = DayMath.days(counter, now: entry.date)
        return ZStack {
            Ring(progress: DayMath.progress(counter, now: entry.date), lineWidth: 3, trackWidth: 2, dotSize: 5, style: .vibrant)
                .padding(5)
                .widgetAccentable()
            if DayMath.showsSun(counter, now: entry.date) {
                Text(verbatim: "☀️")
                    .font(.system(size: 20))
            } else {
                Text("\(n)")
                    .font(Theme.numeral(n >= 100 ? 22 : 26, weight: .thin))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.horizontal, 10)
            }
        }
        .containerBackground(for: .widget) { AccessoryWidgetBackground() }
    }

    private var empty: some View {
        VStack(spacing: 4) {
            if family != .accessoryCircular {
                Text("No counter")
                    .font(.system(size: 15))
                    .foregroundStyle(.white)
                Text("Open Days to add one.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            } else {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .light))
            }
        }
        .containerBackground(for: .widget) {
            if family == .accessoryCircular { AccessoryWidgetBackground() } else { Theme.surface }
        }
    }
}

struct DaysWidget: Widget {
    let kind = "DaysWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: SelectCounterIntent.self, provider: Provider()) { entry in
            DaysWidgetView(entry: entry)
        }
        .configurationDisplayName("Days")
        .description("One counter, updated every day.")
        .supportedFamilies([.systemSmall, .accessoryCircular])
    }
}

@main
struct DaysWidgetBundle: WidgetBundle {
    var body: some Widget {
        DaysWidget()
    }
}
