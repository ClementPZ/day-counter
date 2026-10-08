import SwiftUI

/// One moment worth a pause: a countdown reaching 0, or a count up milestone.
struct Celebration: Identifiable, Equatable {
    let id: String
    let title: String
    let headline: String
}

/// Remembers which moments were already played, so each plays once.
enum CelebrationLedger {
    private static let key = "celebrated.v1"

    /// The moments due today that were not played yet, marked as played.
    static func claim(_ counters: [Counter], now: Date) -> [Celebration] {
        let defaults = UserDefaults.standard
        var seen = Set(defaults.stringArray(forKey: key) ?? [])
        var due: [Celebration] = []
        let cal = Calendar.current

        for counter in counters where !counter.archived {
            // The date is in the key, so editing it re-arms the moment.
            let stamp = Int(cal.startOfDay(for: counter.date).timeIntervalSince1970)
            let n = DayMath.days(counter, now: now)
            let id: String
            let headline: String
            switch counter.mode {
            case .countdown:
                guard DayMath.daysBetween(now, counter.date) == 0 else { continue }
                id = "\(counter.id)|zero|\(stamp)"
                headline = String(localized: "Today's the day")
            case .countUp:
                guard n > 0, DayMath.nextMilestone(counter, now: now) == n else { continue }
                id = "\(counter.id)|\(n)|\(stamp)"
                headline = String(localized: "unit-\(n)")
            }
            guard !seen.contains(id) else { continue }
            seen.insert(id)
            due.append(Celebration(id: id, title: counter.title, headline: headline))
        }

        defaults.set(Array(seen), forKey: key)
        return due
    }
}

/// Full screen pause with the counter's title, confetti and a haptic from the host.
struct CelebrationView: View {
    let celebration: Celebration
    let dismiss: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Theme.background.opacity(0.98).ignoresSafeArea()
            if !reduceMotion {
                ConfettiBurst().ignoresSafeArea()
            }
            VStack(spacing: 18) {
                Caption(celebration.headline, size: 13, tracking: 0.24, color: Theme.ringEnd)
                Text(verbatim: celebration.title)
                    .font(Theme.numeral(44, weight: .thin))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.5)
            }
            .padding(.horizontal, 32)
            .accessibilityElement(children: .combine)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: dismiss)
        .accessibilityAddTraits(.isButton)
        .task {
            try? await Task.sleep(for: .seconds(5))
            if !Task.isCancelled { dismiss() }
        }
    }
}

/// A burst from the middle of the screen, falling and fading out.
struct ConfettiBurst: View {
    private struct Piece {
        let vx: Double
        let vy: Double
        let size: Double
        let spin: Double
        let color: Color
    }

    private static let duration = 3.2
    private static let fade = 0.8
    private static let gravity = 900.0
    private static let drag = 3.0

    @State private var pieces: [Piece] = (0..<90).map { _ in
        let angle = Double.random(in: 0..<(2 * .pi))
        let speed = Double.random(in: 220...640)
        return Piece(
            vx: cos(angle) * speed,
            vy: sin(angle) * speed - 260,
            size: Double.random(in: 6...11),
            spin: Double.random(in: -8...8),
            color: [Theme.ringStart, Theme.ringEnd, .white, Theme.muted].randomElement()!
        )
    }
    @State private var start = Date()

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSince(start)
                guard t < Self.duration else { return }
                let alpha = min(1, (Self.duration - t) / Self.fade)
                let glide = (1 - exp(-Self.drag * t)) / Self.drag
                for piece in pieces {
                    let x = size.width / 2 + piece.vx * glide
                    let y = size.height * 0.42 + piece.vy * glide + 0.5 * Self.gravity * t * t
                    var c = context
                    c.opacity = alpha
                    c.translateBy(x: x, y: y)
                    c.rotate(by: .radians(piece.spin * t))
                    c.fill(
                        Path(CGRect(x: -piece.size / 2, y: -piece.size / 4, width: piece.size, height: piece.size / 2)),
                        with: .color(piece.color)
                    )
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
