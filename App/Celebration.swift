import SwiftUI

/// One moment worth a pause: a countdown reaching 0, or a count up milestone.
struct Celebration: Identifiable, Equatable {
    let id: String
    let title: String
    let headline: String
    /// The day itself, a countdown at 0, adds an emoji burst to the confetti.
    var emojiBurst: Bool = false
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
            var emojiBurst = false
            switch counter.mode {
            case .countdown:
                guard DayMath.daysBetween(now, counter.date) == 0 else { continue }
                id = "\(counter.id)|zero|\(stamp)"
                headline = String(localized: "Today's the day")
                emojiBurst = true
            case .countUp:
                guard n > 0, DayMath.nextMilestone(counter, now: now) == n else { continue }
                id = "\(counter.id)|\(n)|\(stamp)"
                headline = String(localized: "unit-\(n)")
            }
            guard !seen.contains(id) else { continue }
            seen.insert(id)
            due.append(Celebration(id: id, title: counter.title, headline: headline, emojiBurst: emojiBurst))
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
                ConfettiBurst(emojiCount: celebration.emojiBurst ? 240 : 0).ignoresSafeArea()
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

/// A burst from the middle of the screen, falling and fading out. Emojis come in three waves, big and fast.
struct ConfettiBurst: View {
    private struct Piece {
        let vx: Double
        let vy: Double
        let size: Double
        let spin: Double
        let color: Color
        /// Seconds after the start, so the emojis go off in waves.
        var delay: Double = 0
        /// Drawn as text instead of a rectangle when set.
        var emoji: String? = nil
    }

    let emojiCount: Int
    private static let emojis = ["🎉", "🥳", "🎊", "✨", "🎈"]
    /// The size every emoji is drawn at once, then scaled per piece.
    private static let symbolSize = 48.0

    private static let duration = 4.4
    private static let fade = 0.8
    private static let gravity = 900.0
    private static let drag = 2.2

    @State private var pieces: [Piece] = []
    @State private var start = Date()

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let now = timeline.date.timeIntervalSince(start)
                for piece in pieces {
                    let t = now - piece.delay
                    let life = Self.duration - piece.delay
                    guard t >= 0, t < life else { continue }
                    let glide = (1 - exp(-Self.drag * t)) / Self.drag
                    var c = context
                    c.opacity = min(1, (life - t) / Self.fade)
                    c.translateBy(
                        x: size.width / 2 + piece.vx * glide,
                        y: size.height * 0.42 + piece.vy * glide + 0.5 * Self.gravity * t * t
                    )
                    c.rotate(by: .radians(piece.spin * t))
                    if let emoji = piece.emoji, let symbol = context.resolveSymbol(id: emoji) {
                        let scale = piece.size / Self.symbolSize
                        c.scaleBy(x: scale, y: scale)
                        c.draw(symbol, at: .zero)
                        continue
                    }
                    c.fill(
                        Path(CGRect(x: -piece.size / 2, y: -piece.size / 4, width: piece.size, height: piece.size / 2)),
                        with: .color(piece.color)
                    )
                }
            } symbols: {
                ForEach(Self.emojis, id: \.self) { emoji in
                    Text(verbatim: emoji).font(.system(size: Self.symbolSize)).tag(emoji)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            guard pieces.isEmpty else { return }
            let confetti = (0..<(emojiCount > 0 ? 160 : 90)).map { _ in Self.piece(emoji: nil, wave: 0) }
            let waves = [0.0, 0.3, 0.6]
            let emojis = (0..<emojiCount).map { i in Self.piece(emoji: Self.emojis.randomElement(), wave: waves[i % waves.count]) }
            pieces = confetti + emojis
            start = Date()
        }
    }

    private static func piece(emoji: String?, wave: Double) -> Piece {
        let angle = Double.random(in: 0..<(2 * .pi))
        let isEmoji = emoji != nil
        let speed = isEmoji ? Double.random(in: 350...1300) : Double.random(in: 250...800)
        return Piece(
            vx: cos(angle) * speed,
            vy: sin(angle) * speed - (isEmoji ? 500 : 300),
            size: isEmoji ? Double.random(in: 30...72) : Double.random(in: 8...15),
            spin: Double.random(in: -4...4),
            color: [Theme.ringStart, Theme.ringEnd, .white, Theme.muted].randomElement()!,
            delay: wave,
            emoji: emoji
        )
    }
}
