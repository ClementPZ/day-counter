import AppIntents

/// A counter as the widget configuration sees it.
struct CounterEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Counter"
    static var defaultQuery = CounterQuery()

    var id: UUID
    var title: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)")
    }

    init(_ counter: Counter) {
        id = counter.id
        title = counter.title
    }
}

struct CounterQuery: EntityQuery {
    func entities(for identifiers: [UUID]) async throws -> [CounterEntity] {
        SharedStorage.load().filter { identifiers.contains($0.id) }.map(CounterEntity.init)
    }

    func suggestedEntities() async throws -> [CounterEntity] {
        SharedStorage.load().map(CounterEntity.init)
    }

    func defaultResult() async -> CounterEntity? {
        let all = SharedStorage.load()
        return (all.first { !$0.archived } ?? all.first).map(CounterEntity.init)
    }
}

struct SelectCounterIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Choose a counter"
    static var description = IntentDescription("Pick the counter this widget shows.")

    @Parameter(title: "Counter")
    var counter: CounterEntity?

    init() {}
}
