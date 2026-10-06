import Foundation
import Observation
import WidgetKit

@Observable
final class CounterStore {
    private(set) var counters: [Counter]

    init() {
        counters = SharedStorage.load()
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
        persist()
    }

    /// Notes show neither on the widget nor in a notification, so a change to
    /// them skips both reloads. A widget reload per tick would eat WidgetKit's
    /// daily refresh budget for nothing.
    func updateNotes(of id: UUID, _ change: (inout Counter) -> Void) {
        guard let i = counters.firstIndex(where: { $0.id == id }) else { return }
        change(&counters[i])
        SharedStorage.save(counters)
    }

    /// Pinning changes neither the widget nor a notification, so it skips both reloads.
    func togglePin(id: UUID) {
        guard let i = counters.firstIndex(where: { $0.id == id }) else { return }
        counters[i].pinned.toggle()
        SharedStorage.save(counters)
    }

    func delete(id: UUID) {
        counters.removeAll { $0.id == id }
        persist()
    }

    private func persist() {
        SharedStorage.save(counters)
        WidgetCenter.shared.reloadAllTimelines()
        NotificationScheduler.reschedule(counters)
    }
}
