import SwiftUI

struct EditSheet: View {
    static let milestoneOptions = [7, 10, 14, 21, 30, 50, 60, 90, 100, 180, 200, 365, 500, 1000]

    @Environment(CounterStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private let original: Counter?
    @State private var title: String
    @State private var mode: CounterMode
    @State private var date: Date
    @State private var countTodayAsDayOne: Bool
    @State private var milestoneEvery: Int?
    @State private var confirmDelete = false
    @State private var inviting = false
    @State private var inviteError: String?
    @State private var sharing: SharePresentation?

    init(counter: Counter?) {
        original = counter
        _title = State(initialValue: counter?.title ?? "")
        _mode = State(initialValue: counter?.mode ?? .countdown)
        _date = State(initialValue: counter?.date ?? Calendar.current.startOfDay(for: .now))
        _countTodayAsDayOne = State(initialValue: counter?.countTodayAsDayOne ?? false)
        _milestoneEvery = State(initialValue: counter?.milestoneEvery)
    }

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    section("Title") {
                        TextField("", text: $title, prompt: Text("Lisbon trip").foregroundStyle(Theme.muted.opacity(0.6)))
                            .font(.system(size: 17))
                            .foregroundStyle(.white)
                            .tint(Theme.ringStart)
                            .submitLabel(.done)
                            .padding(.horizontal, 16)
                            .frame(height: 52)
                            .fieldBackground()
                    }
                    section("Mode") {
                        ModeSwitcher(mode: $mode)
                    }
                    section(mode == .countdown ? "Target date" : "Start date") {
                        DatePicker("", selection: $date, displayedComponents: .date)
                            .datePickerStyle(.wheel)
                            .labelsHidden()
                            .frame(maxWidth: .infinity)
                            .frame(height: 200)
                            .clipped()
                            .fieldBackground()
                    }
                    if mode == .countUp {
                        ToggleRow(label: "Count today as day 1", isOn: $countTodayAsDayOne)
                        section("Milestone · optional") {
                            milestonePicker
                        }
                    }
                    if let original { inviteRow(original.id) }
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            footer
        }
        .background(Theme.surface)
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.surface)
        .presentationCornerRadius(32)
        .confirmationDialog("Delete this counter?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let original { store.delete(id: original.id) }
                dismiss()
            }
        } message: {
            if let original, store.counter(id: original.id)?.role == .owner {
                Text("Guests lose this counter too.")
            }
        }
        .sheet(item: $sharing) { presentation in
            CloudSharingView(
                presentation: presentation,
                onSaved: { Task { await store.cloud.refresh() } },
                onStopped: { store.cloud.stopSharing(id: presentation.id) })
        }
    }

    private var header: some View {
        HStack {
            Button("Cancel") { dismiss() }
                .font(.system(size: 17))
                .foregroundStyle(Theme.muted)
                .frame(width: 72, height: 44, alignment: .leading)
            Caption(original == nil ? String(localized: "New counter") : String(localized: "Edit counter"),
                    size: 12, tracking: 0.24)
                .frame(maxWidth: .infinity)
            Color.clear.frame(width: 72, height: 44)
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
    }

    private func inviteRow(_ id: UUID) -> some View {
        let count = store.counter(id: id)?.guestCount ?? 0
        return VStack(alignment: .leading, spacing: 8) {
            Button { invite(id) } label: {
                HStack {
                    Text("Invite someone")
                        .font(.system(size: 17))
                        .foregroundStyle(.white)
                    Spacer()
                    if inviting {
                        ProgressView().tint(Theme.muted)
                    } else {
                        if count >= CloudSync.guestLimit {
                            Text("Limit reached")
                                .font(.system(size: 15))
                                .foregroundStyle(Theme.muted)
                        } else if count > 0 {
                            Text("\(count) / \(CloudSync.guestLimit)")
                                .font(.system(size: 15))
                                .foregroundStyle(Theme.muted)
                        }
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Theme.muted)
                    }
                }
                .padding(.horizontal, 16)
                .frame(height: 56)
                .fieldBackground()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(inviting)
            if let inviteError {
                Text(inviteError)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
            }
        }
    }

    private func invite(_ id: UUID) {
        inviteError = nil
        inviting = true
        Task {
            defer { inviting = false }
            do {
                let share = try await store.cloud.prepareShare(for: id)
                sharing = SharePresentation(
                    id: id, title: store.counter(id: id)?.title ?? trimmedTitle,
                    share: share, container: store.cloud.container)
            } catch CloudError.noAccount {
                inviteError = String(localized: "Sign in to iCloud in Settings to invite someone.")
            } catch {
                inviteError = String(localized: "Could not reach iCloud. Try again.")
            }
        }
    }

    private var milestonePicker: some View {
        Menu {
            Picker("Milestone", selection: $milestoneEvery) {
                Text("None").tag(Int?.none)
                ForEach(Self.milestoneOptions, id: \.self) { value in
                    Text("Every \(value) days").tag(Int?.some(value))
                }
            }
        } label: {
            HStack {
                Text(milestoneEvery.map { String(localized: "Every \($0) days") } ?? String(localized: "None"))
                    .font(.system(size: 17))
                    .foregroundStyle(milestoneEvery == nil ? Theme.muted : .white)
                Spacer()
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 16)
            .frame(height: 56)
            .fieldBackground()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var footer: some View {
        VStack(spacing: 4) {
            PrimaryButton(title: "Save counter", enabled: !trimmedTitle.isEmpty, action: save)
            if original != nil {
                Button("Delete counter") { confirmDelete = true }
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.muted)
                    .frame(height: 44)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    private func section<Content: View>(_ label: LocalizedStringResource, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Caption(String(localized: label), size: 11, tracking: 0.16)
            content()
        }
    }

    private func save() {
        let isNew = original == nil
        // The stored copy, not the one this sheet opened with: sharing may have started since.
        var counter = original.flatMap { store.counter(id: $0.id) } ?? original
            ?? Counter(title: trimmedTitle, date: date, mode: mode)
        counter.title = trimmedTitle
        counter.mode = mode
        counter.date = Calendar.current.startOfDay(for: date)
        counter.countTodayAsDayOne = mode == .countUp && countTodayAsDayOne
        counter.milestoneEvery = mode == .countUp ? milestoneEvery : nil
        store.upsert(counter)
        dismiss()
        if isNew {
            let counters = store.counters
            Task {
                await NotificationScheduler.requestAuthorizationIfNeeded()
                NotificationScheduler.reschedule(counters)
            }
        }
    }
}
