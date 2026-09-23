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
