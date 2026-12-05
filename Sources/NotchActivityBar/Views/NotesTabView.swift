import SwiftUI

struct NotesTabView: View {
    let controller: NotesController
    var searchText: String = ""
    let onExpandNote: (NoteItem) -> Void
    let onDeleteNote: (NoteItem) -> Void

    @State private var draft = ""
    @FocusState private var isInputFocused: Bool

    private var filteredNotes: [NoteItem] {
        guard !searchText.isEmpty else { return controller.notes }
        return controller.notes.filter { $0.text.localizedCaseInsensitiveContains(searchText) }
    }

    private var canCommit: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            inputRow
            HorizontalCardShelf(
                items: filteredNotes,
                emptySystemImage: !searchText.isEmpty ? "magnifyingglass" : "note.text",
                emptyTitle: !searchText.isEmpty ? "No matches" : "No notes yet",
                emptySubtitle: !searchText.isEmpty ? "Try a different search" : "Jot something down above to save it here"
            ) { note in
                NoteCardView(
                    note: note,
                    onDelete: { onDeleteNote(note) },
                    onExpand: { onExpandNote(note) }
                )
            }
        }
        .padding(.bottom, 16)
    }

    private var inputRow: some View {
        VStack(alignment: .trailing, spacing: 6) {
            TextField("Quick note…", text: $draft, prompt: Theme.prompt("Quick note…"), axis: .vertical)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(Theme.primaryText)
                .lineLimit(3...4)
                .focused($isInputFocused)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(minHeight: 64, alignment: .topLeading)
                .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: Theme.rowCornerRadius, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.rowCornerRadius, style: .continuous)
                        .strokeBorder(isInputFocused ? Theme.cardBorderHover : Theme.cardBorderDefault, lineWidth: 1)
                }
                .onKeyPress(.return, phases: .down) { press in
                    guard press.modifiers.contains(.command) else { return .ignored }
                    commit()
                    return .handled
                }

            HStack(spacing: 6) {
                appleNotesToggle
                Spacer(minLength: 8)
                Text(controller.appleNotesError ?? "⌘⏎ to save")
                    .font(.system(size: 10))
                    .foregroundStyle(controller.appleNotesError == nil ? Theme.tertiaryText : Theme.danger)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .help(controller.appleNotesError ?? "")
                Button("Add", action: commit)
                    .buttonStyle(PillButtonStyle())
                    .font(Theme.Typography.pillLabel)
                    .foregroundStyle(canCommit ? Theme.primaryText : Theme.tertiaryText)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Theme.inactiveTabBackground))
                    .disabled(!canCommit)
            }
        }
        .padding(.horizontal, 20)
    }

    private var appleNotesToggle: some View {
        Button(action: controller.toggleAppleNotesSync) {
            HStack(spacing: 4) {
                Image(systemName: controller.isAppleNotesSyncEnabled ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 10, weight: .semibold))
                Text("Apple Notes")
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundStyle(controller.isAppleNotesSyncEnabled ? Theme.primaryText : Theme.tertiaryText)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(Theme.inactiveTabBackground))
        }
        .buttonStyle(PillButtonStyle())
        .help("Also save new notes straight into Apple Notes")
        .accessibilityLabel("Save new notes to Apple Notes")
        .accessibilityAddTraits(controller.isAppleNotesSyncEnabled ? .isSelected : [])
    }

    private func commit() {
        guard canCommit else { return }
        controller.add(draft)
        draft = ""
        isInputFocused = true
    }
}
