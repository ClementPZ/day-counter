import SwiftUI

extension EnvironmentValues {
    /// The day every number is computed for. Refreshed on foreground and at midnight.
    @Entry var today: Date = .now
}

@main
struct DaysApp: App {
    @State private var store = CounterStore()
    @State private var today = Date()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environment(store)
                .environment(\.today, today)
                .preferredColorScheme(.dark)
                .onChange(of: scenePhase) { _, phase in
                    guard phase == .active else { return }
                    today = .now
                    // Milestone notifications are scheduled a few ahead, roll the window forward.
                    NotificationScheduler.reschedule(store.counters)
                }
                .onReceive(
                    NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)
                ) { _ in
                    today = .now
                }
        }
    }
}
