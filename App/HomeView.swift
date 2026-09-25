import SwiftUI

/// What the sheet edits: a new counter, or an existing one.
enum SheetTarget: Identifiable {
    case new
    case edit(Counter)

    var id: String {
        switch self {
        case .new: "new"
        case .edit(let c): c.id.uuidString
        }
    }
}

struct HomeView: View {
    @Environment(CounterStore.self) private var store
    @State private var path: [UUID] = []
    @State private var sheet: SheetTarget?

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                Theme.background.ignoresSafeArea()
                VStack(spacing: 0) {
                    TopBar(title: "Days") {
                        Color.clear
                    } trailing: {
                        IconButton(systemName: "plus", bordered: true, color: Theme.ringEnd) { sheet = .new }
                            .accessibilityLabel("New counter")
                    }
                    if store.counters.isEmpty {
                        EmptyState { sheet = .new }
                    } else {
                        list
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: UUID.self) { id in
                DetailView(id: id)
            }
        }
        .sheet(item: $sheet) { target in
            switch target {
            case .new: EditSheet(counter: nil)
            case .edit(let counter): EditSheet(counter: counter)
            }
        }
        .onOpenURL { url in
            // days://counter/<uuid>, from a widget tap.
            guard url.scheme == "days", url.host == "counter",
                  let id = UUID(uuidString: url.lastPathComponent),
                  store.counter(id: id) != nil else { return }
            sheet = nil
            path = [id]
        }
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(store.counters) { counter in
                    NavigationLink(value: counter.id) {
                        CounterCard(counter: counter)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Edit", systemImage: "pencil") { sheet = .edit(counter) }
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            store.delete(id: counter.id)
                        }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 32)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
    }
}

struct CounterCard: View {
    let counter: Counter
    @Environment(\.today) private var today

    var body: some View {
        let n = DayMath.days(counter, now: today)
        HStack(alignment: .bottom, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(counter.title)
                    .font(.system(size: 17))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Caption(counter.mode.label, size: 11, tracking: 0.14)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            VStack(alignment: .trailing, spacing: 4) {
                Text("\(n)")
                    .font(Theme.numeral(60))
                    .tracking(-1.8)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(DayMath.unit(n))
                    .font(.system(size: 13))
                    .tracking(0.52)
                    .foregroundStyle(Theme.muted)
            }
            .frame(maxHeight: .infinity, alignment: .bottomTrailing)
        }
        .padding(20)
        .frame(height: 128)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .opacity(hasPassed ? 0.8 : 1)
        .accessibilityElement(children: .combine)
    }

    /// A countdown whose date is behind us, dimmed until it is edited or deleted.
    private var hasPassed: Bool {
        counter.mode == .countdown && DayMath.daysBetween(today, counter.date) < 0
    }
}

struct EmptyState: View {
    let onNew: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Ring(progress: nil, lineWidth: 1.5, dotSize: 8)
                ThinPlus()
                    .stroke(Theme.muted, lineWidth: 1.5)
                    .frame(width: 34, height: 34)
            }
            .frame(width: 208, height: 208)
            .padding(.top, 133)
            Text("No counters yet")
                .font(.system(size: 22))
                .foregroundStyle(.white)
                .padding(.top, 40)
            Text("Count down to a date, or count the days since one.")
                .font(.system(size: 15))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .frame(width: 280)
                .padding(.top, 8)
            PrimaryButton(title: "New counter", width: 200, action: onNew)
                .padding(.top, 32)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

private struct ThinPlus: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.move(to: CGPoint(x: rect.minX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return p
    }
}
