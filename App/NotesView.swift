import SwiftUI

/// A counter's notes: one list of lines, shown as a checklist or as free text.
/// Reached from the detail screen only, never shown on the widget.
struct NotesView: View {
    let id: UUID
    @Environment(CounterStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ""
    @FocusState private var drafting: Bool

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            if let counter = store.counter(id: id) {
                VStack(spacing: 0) {
                    TopBar(title: String(localized: "Notes"), size: 13, tracking: 0.24) {
                        IconButton(systemName: "chevron.left") { dismiss() }
                            .accessibilityLabel("Back")
                    } trailing: {
                        Color.clear
                    }
                    Text(counter.title)
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                        .padding(.horizontal, 24)
                    if let mode = counter.notesMode {
                        notes(counter, mode: mode)
                    } else {
                        chooser
                    }
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: First use

    private var chooser: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("How do you want to keep these notes?")
                .font(.system(size: 22))
                .foregroundStyle(.white)
                .padding(.bottom, 12)
            choice(.checklist, detail: "Lines you tick off")
            choice(.text, detail: "Plain lines, no boxes")
            Text("You can switch later.")
                .font(.system(size: 14))
                .foregroundStyle(Theme.muted)
                .padding(.top, 4)
            Spacer()
        }
        .padding(.horizontal, 24)
        .padding(.top, 48)
    }

    private func choice(_ mode: NotesMode, detail: LocalizedStringResource) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) {
                store.updateNotes(of: id) { $0.notesMode = mode }
            }
        } label: {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(mode.label)
                        .font(.system(size: 17))
                        .foregroundStyle(.white)
                    Text(detail)
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 0)
            }
            .padding(20)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: The list

    private func notes(_ counter: Counter, mode: NotesMode) -> some View {
        VStack(spacing: 0) {
            ModeSwitcher(mode: Binding(
                get: { mode },
                set: { new in store.updateNotes(of: id) { $0.notesMode = new } }
            ))
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 8)
            if counter.notes.isEmpty {
                Text("No lines yet")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(counter.notes) { line in
                        row(line, checklist: mode == .checklist)
                            .listRowBackground(Theme.surface)
                            .listRowSeparatorTint(Theme.hairlineStrong)
                            .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                    }
                    .onDelete { offsets in
                        store.updateNotes(of: id) { $0.notes.remove(atOffsets: offsets) }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .scrollDismissesKeyboard(.interactively)
                .contentMargins(.horizontal, 24, for: .scrollContent)
            }
        }
        .safeAreaInset(edge: .bottom) { composer }
    }

    @ViewBuilder
    private func row(_ line: NoteLine, checklist: Bool) -> some View {
        let text = Text(line.text)
            .font(.system(size: 17))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 14)
        if checklist {
            Button {
                store.updateNotes(of: id) { counter in
                    guard let i = counter.notes.firstIndex(where: { $0.id == line.id }) else { return }
                    counter.notes[i].done.toggle()
                }
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: line.done ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 22, weight: .light))
                        .foregroundStyle(line.done ? Theme.ringEnd : Theme.muted)
                    text
                        .foregroundStyle(line.done ? Theme.muted : .white)
                        .strikethrough(line.done, color: Theme.muted)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(line.done ? String(localized: "Checked") : String(localized: "Not checked"))
        } else {
            text.foregroundStyle(.white)
        }
    }

    private var composer: some View {
        HStack(spacing: 8) {
            TextField("", text: $draft, prompt: Text("Add a line").foregroundStyle(Theme.muted.opacity(0.6)))
                .font(.system(size: 17))
                .foregroundStyle(.white)
                .tint(Theme.ringStart)
                .focused($drafting)
                .submitLabel(.return)
                .onSubmit(add)
            Button(action: add) {
                Image(systemName: "plus")
                    .font(.system(size: 17, weight: .light))
                    .foregroundStyle(trimmedDraft.isEmpty ? Theme.muted : Theme.ringEnd)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(trimmedDraft.isEmpty)
            .accessibilityLabel("Add line")
        }
        .padding(.leading, 16)
        .padding(.trailing, 4)
        .frame(height: 52)
        .fieldBackground()
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(Theme.background)
    }

    private var trimmedDraft: String {
        draft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Adds the line and keeps the keyboard up, so a list is typed in one go.
    private func add() {
        let text = trimmedDraft
        guard !text.isEmpty else { return }
        store.updateNotes(of: id) { $0.notes.append(NoteLine(text: text)) }
        draft = ""
        drafting = true
    }
}
