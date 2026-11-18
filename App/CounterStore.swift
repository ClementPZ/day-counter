import Foundation
import Observation
import WidgetKit

@MainActor
@Observable
final class CounterStore {
    private(set) var counters: [Counter]
    /// A message for the user that no screen asked for, such as a share link that failed to open.
    var notice: String?
    /// The checklist line being typed in, a remote edit leaves its text alone.
    @ObservationIgnored var editingNoteID: UUID?
    @ObservationIgnored lazy var cloud = CloudSync(store: self)

    init() {
        counters = SharedStorage.load()
        // Nothing touches iCloud until a counter is shared or joined.
        if counters.contains(where: { $0.role != .local }) { cloud.start() }
    }

    func counter(id: UUID) -> Counter? {
        counters.first { $0.id == id }
    }

    func upsert(_ counter: Counter) {
        if let i = counters.firstIndex(where: { $0.id == counter.id }) {
            counters[i] = counter
        } else {
            counters.append(counter)
        }
        cloud.counterChanged(counter)
        persist()
    }

    /// Notes show neither on the widget nor in a notification, so a change to
    /// them skips both reloads. A widget reload per tick would eat WidgetKit's
    /// daily refresh budget for nothing.
    func updateNotes(of id: UUID, _ change: (inout Counter) -> Void) {
        guard let i = counters.firstIndex(where: { $0.id == id }) else { return }
        let before = counters[i].notes
        change(&counters[i])
        guard counters[i].role != .local else {
            SharedStorage.save(counters)
            return
        }
        orderNotes(at: i)
        SharedStorage.save(counters)
        let role = counters[i].role
        let after = counters[i].notes
        let old = Dictionary(uniqueKeysWithValues: before.map { ($0.id, $0) })
        for line in after where old[line.id] != line { cloud.noteChanged(counterID: id, role: role, note: line) }
        let kept = Set(after.map(\.id))
        for line in before where !kept.contains(line.id) { cloud.noteDeleted(counterID: id, role: role, noteID: line.id) }
    }

    /// Long press and drag of a checklist line: it takes the place of the line it is dropped on.
    /// A shared counter renumbers its lines, so the new order reaches the others.
    func moveNote(of id: UUID, moving: UUID, onto target: UUID) {
        updateNotes(of: id) { counter in
            guard moving != target,
                  let from = counter.notes.firstIndex(where: { $0.id == moving }),
                  let to = counter.notes.firstIndex(where: { $0.id == target }) else { return }
            counter.notes.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
            if counter.role != .local {
                for j in counter.notes.indices { counter.notes[j].order = Double(j + 1) * 1024 }
            }
        }
    }

    /// Pinning changes neither the widget nor a notification, so it skips both reloads.
    func togglePin(id: UUID) {
        guard let i = counters.firstIndex(where: { $0.id == id }) else { return }
        counters[i].pinned.toggle()
        SharedStorage.save(counters)
    }

    /// Archiving unpins, and reloads the widgets and notifications, which skip archived counters.
    func toggleArchive(id: UUID) {
        guard let i = counters.firstIndex(where: { $0.id == id }) else { return }
        counters[i].archived.toggle()
        if counters[i].archived { counters[i].pinned = false }
        persist()
    }

    func delete(id: UUID) {
        guard let counter = counter(id: id) else { return }
        counters.removeAll { $0.id == id }
        cloud.counterDeleted(counter)
        persist()
    }

    // MARK: Sharing

    /// Marks a counter as owned and gives every typed line a place in the order. Nil when it is gone or not the owner's.
    func beginSharing(id: UUID) -> Counter? {
        guard let i = counters.firstIndex(where: { $0.id == id }), counters[i].role != .guest else { return nil }
        counters[i].role = .owner
        orderNotes(at: i)
        SharedStorage.save(counters)
        return counters[i]
    }

    /// Back to a private counter.
    func endSharing(id: UUID) {
        guard let i = counters.firstIndex(where: { $0.id == id }) else { return }
        counters[i].role = .local
        counters[i].guestCount = 0
        SharedStorage.save(counters)
    }

    func setGuestCount(_ id: UUID, _ count: Int) {
        guard let i = counters.firstIndex(where: { $0.id == id }), counters[i].guestCount != count else { return }
        counters[i].guestCount = count
        SharedStorage.save(counters)
    }

    /// Signed out of iCloud: counters shared by this account stay as private ones, joined counters go.
    func dropSharing() {
        counters.removeAll { $0.role == .guest }
        for i in counters.indices where counters[i].role == .owner {
            counters[i].role = .local
            counters[i].guestCount = 0
        }
        persist()
    }

    /// A counter, as CloudKit has it. Notes and the pin stay as they are here.
    func applyRemote(_ remote: RemoteCounter, role: ShareRole) {
        var counter = counter(id: remote.id) ?? Counter(id: remote.id, title: remote.title, date: remote.date, mode: remote.mode)
        let before = counter
        counter.title = remote.title
        counter.date = remote.date
        counter.mode = remote.mode
        counter.countTodayAsDayOne = remote.countTodayAsDayOne
        counter.milestoneEvery = remote.milestoneEvery
        counter.createdAt = remote.createdAt
        counter.role = role
        guard counter != before || self.counter(id: remote.id) == nil else { return }
        if let i = counters.firstIndex(where: { $0.id == remote.id }) { counters[i] = counter } else { counters.append(counter) }
        persist()
    }

    /// One checklist line, as CloudKit has it. False when its counter is not here yet.
    func applyRemote(_ remote: RemoteNote, counterID: UUID) -> Bool {
        guard let i = counters.firstIndex(where: { $0.id == counterID }) else { return false }
        if let j = counters[i].notes.firstIndex(where: { $0.id == remote.id }) {
            if editingNoteID != remote.id { counters[i].notes[j].text = remote.text }
            counters[i].notes[j].done = remote.done
            counters[i].notes[j].order = remote.order
        } else {
            counters[i].notes.append(NoteLine(id: remote.id, text: remote.text, done: remote.done, order: remote.order))
        }
        sortNotes(at: i)
        SharedStorage.save(counters)
        return true
    }

    func applyRemoteNoteDeletion(_ id: UUID, counterID: UUID) {
        guard let i = counters.firstIndex(where: { $0.id == counterID }) else { return }
        counters[i].notes.removeAll { $0.id == id }
        SharedStorage.save(counters)
    }

    /// The counter was deleted or unshared elsewhere, only a counter with this role goes.
    func removeRemote(_ id: UUID, role: ShareRole) {
        guard counter(id: id)?.role == role else { return }
        counters.removeAll { $0.id == id }
        persist()
    }

    /// Typed lines of a shared counter get a place in the order, a line nobody typed in has none yet.
    private func orderNotes(at i: Int) {
        var next = (counters[i].notes.compactMap(\.order).max() ?? -1024) + 1024
        for j in counters[i].notes.indices where counters[i].notes[j].order == nil && !counters[i].notes[j].text.isEmpty {
            counters[i].notes[j].order = next
            next += 1024
        }
    }

    /// By order, untouched lines last and in the order they were, ties on the id.
    private func sortNotes(at i: Int) {
        let notes = counters[i].notes.enumerated().sorted { a, b in
            switch (a.element.order, b.element.order) {
            case let (x?, y?): x != y ? x < y : a.element.id.uuidString < b.element.id.uuidString
            case (nil, nil): a.offset < b.offset
            case (_?, nil): true
            case (nil, _?): false
            }
        }
        counters[i].notes = notes.map(\.element)
    }

    private func persist() {
        SharedStorage.save(counters)
        WidgetCenter.shared.reloadAllTimelines()
        NotificationScheduler.reschedule(counters)
    }
}
