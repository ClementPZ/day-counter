import CloudKit
import SwiftUI

struct DetailView: View {
    let id: UUID
    @Environment(CounterStore.self) private var store
    @Environment(\.today) private var today
    @Environment(\.dismiss) private var dismiss
    @State private var editing: Counter?
    @State private var confirmRemove = false
    @State private var sharing: SharePresentation?
    @State private var preparingShare = false
    @State private var shareError: String?
    @FocusState private var focusedLine: UUID?

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            if let counter = store.counter(id: id) {
                content(counter)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $editing) { EditSheet(counter: $0) }
        .sheet(item: $sharing) { presentation in
            CloudSharingView(
                presentation: presentation,
                onSaved: { Task { await store.cloud.refresh() } },
                onStopped: { store.cloud.stopSharing(id: presentation.id) })
        }
        .confirmationDialog(
            store.counter(id: id)?.role == .guest ? "Leave this counter?" : "Delete this counter?",
            isPresented: $confirmRemove, titleVisibility: .visible
        ) {
            Button(store.counter(id: id)?.role == .guest ? "Leave" : "Delete", role: .destructive) { store.delete(id: id) }
            Button("Cancel", role: .cancel) {}
        } message: {
            if store.counter(id: id)?.role == .owner { Text("Guests lose this counter too.") }
        }
        .alert("Share", isPresented: Binding(get: { shareError != nil }, set: { if !$0 { shareError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(shareError ?? "")
        }
        .overlay {
            if preparingShare {
                ZStack {
                    Color.black.opacity(0.35).ignoresSafeArea()
                    ProgressView().tint(Theme.muted)
                }
            }
        }
        .onChange(of: focusedLine) { _, line in store.editingNoteID = line }
        .onChange(of: store.counter(id: id) == nil) { _, deleted in
            if deleted { dismiss() }
        }
        .onAppear {
            // The checklist always shows at least one row, ready to type into,
            // so there is nothing to add before there is something to tick.
            if let counter = store.counter(id: id), counter.notes.isEmpty {
                store.updateNotes(of: id) { $0.notes = [NoteLine(text: "")] }
            }
        }
    }

    private func content(_ counter: Counter) -> some View {
        let n = DayMath.days(counter, now: today)
        let lines = captionLines(counter, days: n)
        return VStack(spacing: 0) {
            TopBar(title: counter.title, size: 13, tracking: 0.24) {
                IconButton(systemName: "chevron.left") { dismiss() }
                    .accessibilityLabel("Back")
            } trailing: {
                actionsMenu(counter)
            }
            ScrollView {
                VStack(spacing: 0) {
                    ZStack {
                        Ring(progress: DayMath.progress(counter, now: today), lineWidth: 3, dotSize: 6)
                        if DayMath.showsSun(counter, now: today) {
                            Text(verbatim: "☀️")
                                .font(.system(size: 88))
                        } else {
                            VStack(spacing: 2) {
                                Text("\(n)")
                                    .font(Theme.numeral(124))
                                    .tracking(-3.7)
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.4)
                                    .padding(.horizontal, 36)
                                Text(DayMath.unit(n))
                                    .font(.system(size: 15))
                                    .tracking(0.6)
                                    .foregroundStyle(Theme.muted)
                            }
                        }
                    }
                    .frame(width: 320, height: 320)
                    .padding(.top, 107)
                    .accessibilityElement(children: .combine)
                    VStack(spacing: 8) {
                        Text(lines.primary)
                            .font(.system(size: 17))
                            .foregroundStyle(.white)
                        Text(lines.secondary)
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.muted)
                    }
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .padding(.top, 46)
                    notesSection(counter)
                        .padding(.top, 32)
                        .padding(.bottom, 24)
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    // MARK: Actions

    /// Share and edit belong to the owner. Archive is personal, delete is a leave for a guest.
    private func actionsMenu(_ counter: Counter) -> some View {
        Menu {
            if counter.role != .guest {
                Button { share(counter) } label: {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                if counter.role == .owner {
                    Button { manageGuests(counter) } label: {
                        Label(guestsTitle(counter), systemImage: "person.2")
                    }
                }
                Button { editing = counter } label: {
                    Label("Edit", systemImage: "pencil")
                }
                Divider()
            }
            Button {
                store.toggleArchive(id: id)
                dismiss()
            } label: {
                Label(counter.archived ? "Unarchive" : "Archive",
                      systemImage: counter.archived ? "tray.and.arrow.up" : "archivebox")
            }
            Divider()
            Button(role: .destructive) { confirmRemove = true } label: {
                Label(counter.role == .guest ? "Leave" : "Delete",
                      systemImage: counter.role == .guest ? "rectangle.portrait.and.arrow.right" : "trash")
            }
        } label: {
            IconGlyph(systemName: "ellipsis")
                .rotationEffect(.degrees(90))
        }
        .accessibilityLabel("More")
    }

    private func guestsTitle(_ counter: Counter) -> String {
        counter.guestCount > 0
            ? "\(String(localized: "Guests")) · \(counter.guestCount) / \(CloudSync.guestLimit)"
            : String(localized: "Guests")
    }

    /// The link goes out through the standard share sheet, in a message that names the counter and the app.
    private func share(_ counter: Counter) {
        prepareShare(counter) { share in
            guard let url = share.url else {
                shareError = String(localized: "Could not reach iCloud. Try again.")
                return
            }
            let title = store.counter(id: counter.id)?.title ?? counter.title
            let invitation = String(localized: "Join “\(title)” on Days")
            let getApp = String(localized: "Get the app")
            ActivityPresenter.present(["\(invitation)\n\(url.absoluteString)\n\n\(getApp)\n\(CloudSync.appStoreURL.absoluteString)"])
        }
    }

    /// Apple's own guest list: see who joined, remove someone, stop sharing.
    private func manageGuests(_ counter: Counter) {
        prepareShare(counter) { share in
            sharing = SharePresentation(
                id: counter.id, title: store.counter(id: counter.id)?.title ?? counter.title,
                share: share, container: store.cloud.container)
        }
    }

    private func prepareShare(_ counter: Counter, then present: @escaping (CKShare) -> Void) {
        shareError = nil
        preparingShare = true
        Task {
            defer { preparingShare = false }
            do {
                present(try await store.cloud.prepareShare(for: counter.id))
            } catch CloudError.noAccount {
                shareError = String(localized: "Sign in to iCloud in Settings to invite someone.")
            } catch CloudError.limitReached {
                shareError = String(localized: "This counter already has \(CloudSync.guestLimit) guests.")
            } catch {
                shareError = String(localized: "Could not reach iCloud. Try again.")
            }
        }
    }

    // MARK: Notes

    private func notesSection(_ counter: Counter) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Caption("Notes", size: 11, tracking: 0.14)
            VStack(spacing: 0) {
                ForEach(counter.notes) { line in
                    noteRow(line)
                        .draggable(line.id.uuidString)
                        .dropDestination(for: String.self) { items, _ in
                            guard let raw = items.first, let from = UUID(uuidString: raw) else { return false }
                            store.moveNote(of: id, moving: from, onto: line.id)
                            return true
                        }
                    if line.id != counter.notes.last?.id {
                        Divider().overlay(Theme.hairlineStrong)
                    }
                }
            }
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
            IconButton(systemName: "plus", bordered: true, color: Theme.ringEnd, action: addLine)
                .accessibilityLabel("Add line")
        }
        .padding(.horizontal, 24)
    }

    private func noteRow(_ line: NoteLine) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Button {
                store.updateNotes(of: id) { counter in
                    guard let i = counter.notes.firstIndex(where: { $0.id == line.id }) else { return }
                    counter.notes[i].done.toggle()
                }
            } label: {
                Image(systemName: line.done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22, weight: .light))
                    .foregroundStyle(line.done ? Theme.ringEnd : Theme.muted)
                    .frame(height: 52)
            }
            .buttonStyle(.plain)
            .accessibilityValue(line.done ? String(localized: "Checked") : String(localized: "Not checked"))
            TextField("", text: textBinding(for: line.id), prompt: Text("Your checklist").foregroundStyle(Theme.muted.opacity(0.6)), axis: .vertical)
                .font(.system(size: 17))
                .foregroundStyle(line.done ? Theme.muted : .white)
                .strikethrough(line.done, color: Theme.muted)
                .tint(Theme.ringStart)
                .submitLabel(.done)
                .padding(.vertical, 15)
                .frame(maxWidth: .infinity, alignment: .leading)
                .focused($focusedLine, equals: line.id)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
        .contextMenu {
            Button("Delete", systemImage: "trash", role: .destructive) {
                store.updateNotes(of: id) { $0.notes.removeAll { $0.id == line.id } }
            }
        }
    }

    /// A binding straight into the store, so typing saves as it goes, the
    /// same as every other field on this screen.
    private func textBinding(for lineID: UUID) -> Binding<String> {
        Binding(
            get: { store.counter(id: id)?.notes.first(where: { $0.id == lineID })?.text ?? "" },
            set: { newValue in
                // A multi line field takes Return as a new line, a checklist line wants it as Done.
                let ended = newValue.contains("\n")
                let text = newValue.replacingOccurrences(of: "\n", with: "")
                store.updateNotes(of: id) { counter in
                    guard let i = counter.notes.firstIndex(where: { $0.id == lineID }) else { return }
                    counter.notes[i].text = text
                }
                if ended { focusedLine = nil }
            }
        )
    }

    private func addLine() {
        let line = NoteLine(text: "")
        store.updateNotes(of: id) { $0.notes.append(line) }
        focusedLine = line.id
    }

    private func captionLines(_ c: Counter, days n: Int) -> (primary: String, secondary: String) {
        let date = DayMath.longDate(c.date, now: today)
        switch c.mode {
        case .countdown:
            let remaining = DayMath.daysBetween(today, c.date)
            if remaining < 0 { return (String(localized: "Passed on \(date)"), String(localized: "Edit to set a new date")) }
            if remaining == 0 { return (String(localized: "Today is the day"), date) }
            let until = String(localized: "Until \(date)")
            if DayMath.daysBetween(c.createdAt, today) <= 0 { return (until, String(localized: "Started today")) }
            let pct = Int(((DayMath.progress(c, now: today) ?? 0) * 100).rounded())
            let started = DayMath.shortDate(c.createdAt, now: today)
            return (until, String(localized: "Started \(started) · \(pct)% of the way"))
        case .countUp:
            if DayMath.daysBetween(c.date, today) < 0 {
                return (String(localized: "Starts \(date)"), String(localized: "Counting begins that day"))
            }
            let since = String(localized: "Since \(date)")
            guard let next = DayMath.nextMilestone(c, now: today) else {
                return (since, String(localized: "No milestone set"))
            }
            if next == n && n > 0 { return (since, String(localized: "\(n) days today, milestone reached")) }
            let left = next - n
            return (since, left == 1
                ? String(localized: "1 day to your \(next)-day milestone")
                : String(localized: "\(left) days to your \(next)-day milestone"))
        }
    }
}
