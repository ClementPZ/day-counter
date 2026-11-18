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

/// Which counters the Home list shows.
enum HomeFilter: String, CaseIterable {
    case all, countdown, countUp

    var label: String {
        switch self {
        case .all: String(localized: "All")
        case .countdown: CounterMode.countdown.label
        case .countUp: CounterMode.countUp.label
        }
    }

    func accepts(_ counter: Counter) -> Bool {
        switch self {
        case .all: true
        case .countdown: counter.mode == .countdown
        case .countUp: counter.mode == .countUp
        }
    }
}

/// The order of the Home list. Pinned counters stay on top whatever the sort.
enum HomeSort: String, CaseIterable, Identifiable {
    case nearest, farthest, recent, title, custom

    var id: String { rawValue }

    var label: String {
        switch self {
        case .nearest: String(localized: "Nearest date")
        case .farthest: String(localized: "Farthest date")
        case .recent: String(localized: "Recently added")
        case .title: String(localized: "A to Z")
        case .custom: String(localized: "Custom order")
        }
    }

    /// "Nearest" is the gap in days between today and the counter's date, a
    /// countdown still to come and a count up started a while ago alike.
    func ordered(_ counters: [Counter], today: Date, custom: [UUID] = []) -> [Counter] {
        func gap(_ c: Counter) -> Int { abs(DayMath.daysBetween(today, c.date)) }
        let sorted: [Counter]
        switch self {
        case .nearest: sorted = counters.sorted { (gap($0), $0.createdAt) < (gap($1), $1.createdAt) }
        case .farthest: sorted = counters.sorted { (gap($0), $0.createdAt) > (gap($1), $1.createdAt) }
        case .recent: sorted = counters.sorted { $0.createdAt > $1.createdAt }
        case .title: sorted = counters.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        case .custom: sorted = Self.customRanked(counters, order: custom)
        }
        return sorted.filter(\.pinned) + sorted.filter { !$0.pinned }
    }

    /// The saved order first, counters it has never seen (added since) above it, newest first.
    static func customRanked(_ counters: [Counter], order: [UUID]) -> [Counter] {
        var rank: [UUID: Int] = [:]
        for (i, id) in order.enumerated() where rank[id] == nil { rank[id] = i }
        return counters.sorted { a, b in
            switch (rank[a.id], rank[b.id]) {
            case let (x?, y?): x < y
            case (_?, nil): false
            case (nil, _?): true
            case (nil, nil): a.createdAt > b.createdAt
            }
        }
    }
}

struct HomeView: View {
    @Environment(CounterStore.self) private var store
    @Environment(\.today) private var today
    @AppStorage("home.filter") private var filter: HomeFilter = .all
    @AppStorage("home.sort") private var sort: HomeSort = .recent
    /// The order picked by hand, counter ids as JSON, kept on this phone like the pin.
    @AppStorage("home.customOrder") private var customOrderJSON = ""
    @State private var editMode: EditMode = .inactive
    @State private var path: [UUID] = []
    @State private var sheet: SheetTarget?
    @State private var pendingDelete: Counter?
    @State private var celebrations: [Celebration] = []

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                Theme.background.ignoresSafeArea()
                VStack(spacing: 0) {
                    TopBar(title: "Days") {
                        if editMode.isEditing {
                            IconButton(systemName: "checkmark", bordered: true, color: Theme.ringEnd) {
                                withAnimation { editMode = .inactive }
                            }
                            .accessibilityLabel("Done")
                        } else if !store.counters.isEmpty {
                            sortMenu
                        }
                    } trailing: {
                        IconButton(systemName: "plus", bordered: true, color: Theme.ringEnd) { sheet = .new }
                            .accessibilityLabel("New counter")
                    }
                    if store.counters.isEmpty {
                        EmptyState { sheet = .new }
                    } else {
                        SegmentedSwitcher(options: HomeFilter.allCases, selection: $filter, label: \.label, fontSize: 13)
                            .padding(.horizontal, 24)
                            .padding(.top, 16)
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
        .confirmationDialog(
            pendingDelete?.role == .guest ? "Leave this counter?" : "Delete this counter?",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible,
            presenting: pendingDelete
        ) { counter in
            Button(counter.role == .guest ? "Leave" : "Delete", role: .destructive) { store.delete(id: counter.id) }
            Button("Cancel", role: .cancel) {}
        } message: { counter in
            if counter.role == .owner {
                Text("Guests lose this counter too.")
            } else {
                Text(verbatim: counter.title)
            }
        }
        .overlay {
            if let current = celebrations.first {
                CelebrationView(celebration: current) {
                    celebrations.removeAll { $0.id == current.id }
                }
                .id(current.id)
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: celebrations.first?.id)
        .sensoryFeedback(trigger: celebrations.first?.id) { _, new in new == nil ? nil : .success }
        .onChange(of: today, initial: true) { queueCelebrations() }
        .onChange(of: sheet?.id) { _, id in if id == nil { queueCelebrations() } }
        .onOpenURL { url in
            // days://counter/<uuid>, from a widget tap.
            guard url.scheme == "days", url.host == "counter",
                  let id = UUID(uuidString: url.lastPathComponent),
                  store.counter(id: id) != nil else { return }
            sheet = nil
            path = [id]
        }
    }

    /// A celebration waits for the Home screen to be free of a sheet, otherwise it plays unseen behind it.
    private func queueCelebrations() {
        guard sheet == nil else { return }
        celebrations.append(contentsOf: CelebrationLedger.claim(store.counters, now: today))
    }

    private var sortMenu: some View {
        Menu {
            Picker("Sort", selection: $sort) {
                ForEach(HomeSort.allCases) { Text($0.label).tag($0) }
            }
        } label: {
            IconGlyph(systemName: "arrow.up.arrow.down", bordered: true)
        }
        .accessibilityLabel("Sort")
    }

    @ViewBuilder
    private var list: some View {
        let items = sort.ordered(store.counters.filter(filter.accepts), today: today, custom: customOrder)
        if items.isEmpty {
            Text(filter == .countdown ? "No countdowns" : "No count ups")
                .font(.system(size: 15))
                .foregroundStyle(Theme.muted)
                .padding(.top, 64)
            Spacer()
        } else {
            let active = items.filter { !$0.archived }
            let archived = items.filter(\.archived)
            List {
                ForEach(active) { row($0) }
                    .onMove { source, destination in move(active, from: source, to: destination) }
                if !archived.isEmpty {
                    archiveDivider
                    ForEach(archived) { row($0) }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .scrollIndicators(.hidden)
            .contentMargins(.top, 10, for: .scrollContent)
            .contentMargins(.bottom, 18, for: .scrollContent)
            .environment(\.editMode, $editMode)
        }
    }

    private var customOrder: [UUID] {
        (try? JSONDecoder().decode([UUID].self, from: Data(customOrderJSON.utf8))) ?? []
    }

    /// The moved counters take the places they held in the saved order, so a filtered list leaves the others where they were.
    private func move(_ shown: [Counter], from source: IndexSet, to destination: Int) {
        var reordered = shown
        reordered.move(fromOffsets: source, toOffset: destination)
        let shownIDs = Set(shown.map(\.id))
        var incoming = reordered.map(\.id).makeIterator()
        let full = HomeSort.customRanked(store.counters.filter { !$0.archived }, order: customOrder).map(\.id)
        let order = full.map { shownIDs.contains($0) ? (incoming.next() ?? $0) : $0 }
        if let data = try? JSONEncoder().encode(order), let json = String(data: data, encoding: .utf8) {
            customOrderJSON = json
        }
    }
}

extension HomeView {
    /// A light line and a small mention, between the counters in play and the archived ones.
    private var archiveDivider: some View {
        VStack(alignment: .leading, spacing: 10) {
            Rectangle().fill(Theme.hairline).frame(height: 1)
            Caption("Archived", size: 11, tracking: 0.14)
        }
        .padding(.top, 14)
        .listRowInsets(EdgeInsets(top: 6, leading: 24, bottom: 6, trailing: 24))
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func row(_ counter: Counter) -> some View {
        Button { if !editMode.isEditing { path.append(counter.id) } } label: { CounterCard(counter: counter) }
            .buttonStyle(.plain)
            .listRowInsets(EdgeInsets(top: 6, leading: 24, bottom: 6, trailing: 24))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .swipeActions(edge: .leading) {
                if !counter.archived {
                    Button {
                        withAnimation(.snappy) { store.togglePin(id: counter.id) }
                    } label: {
                        counter.pinned
                            ? Label("Unpin", systemImage: "pin.slash")
                            : Label("Pin", systemImage: "pin")
                    }
                    .tint(Theme.ringStart)
                } else {
                    Button {
                        withAnimation(.snappy) { store.toggleArchive(id: counter.id) }
                    } label: {
                        Label("Unarchive", systemImage: "tray.and.arrow.up")
                    }
                    .tint(Theme.ringStart)
                }
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                Button(counter.role == .guest ? "Leave" : "Delete", systemImage: counter.role == .guest ? "rectangle.portrait.and.arrow.right" : "trash", role: .destructive) { pendingDelete = counter }
                if !counter.archived {
                    Button {
                        withAnimation(.snappy) { store.toggleArchive(id: counter.id) }
                    } label: {
                        Label("Archive", systemImage: "archivebox")
                    }
                    .tint(Theme.muted)
                }
            }
            .contextMenu {
                if counter.role != .guest {
                    Button("Edit", systemImage: "pencil") { sheet = .edit(counter) }
                }
                if !counter.archived {
                    Button("Move", systemImage: "arrow.up.arrow.down") {
                        sort = .custom
                        withAnimation { editMode = .active }
                    }
                }
                Button(counter.archived ? "Unarchive" : "Archive",
                       systemImage: counter.archived ? "tray.and.arrow.up" : "archivebox") {
                    withAnimation(.snappy) { store.toggleArchive(id: counter.id) }
                }
                Button(counter.role == .guest ? "Leave" : "Delete", systemImage: counter.role == .guest ? "rectangle.portrait.and.arrow.right" : "trash", role: .destructive) { pendingDelete = counter }
            }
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
                Caption(counter.role == .local ? counter.mode.label : "\(counter.mode.label) · \(String(localized: "Shared"))",
                        size: 11, tracking: 0.14)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            if DayMath.showsSun(counter, now: today) {
                Text(verbatim: "☀️")
                    .font(.system(size: 44))
                    .frame(maxHeight: .infinity)
            } else {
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
        }
        .padding(20)
        .frame(height: 128)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(alignment: .topTrailing) {
            if counter.pinned {
                Image(systemName: "pin.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.ringEnd)
                    .padding(14)
                    .accessibilityLabel("Pinned")
            }
        }
        .opacity(counter.archived ? 0.5 : hasPassed ? 0.8 : 1)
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
