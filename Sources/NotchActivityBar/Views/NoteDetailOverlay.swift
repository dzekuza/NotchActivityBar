import AppKit
import SwiftUI

struct NoteDetailOverlay: View {
    let note: NoteItem
    let onDelete: () -> Void
    let onClose: () -> Void
    let onSave: (String) -> Void

    @State private var showCopiedConfirmation = false
    @State private var isEditing: Bool
    @State private var editedText: String
    @FocusState private var isEditorFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(note: NoteItem, onDelete: @escaping () -> Void, onClose: @escaping () -> Void, onSave: @escaping (String) -> Void) {
        self.note = note
        self.onDelete = onDelete
        self.onClose = onClose
        self.onSave = onSave
        _isEditing = State(initialValue: true)
        _editedText = State(initialValue: note.text)
    }

    var body: some View {
        PanelModalContainer(onClose: onClose) {
            Image(systemName: "note.text")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.secondaryText)
            Text(note.relativeTime)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Theme.tertiaryText)
        } headerTrailing: {
            if showCopiedConfirmation {
                Text("Copied")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.secondaryText)
                    .transition(.opacity)
            }
            if isEditing {
                Button("Cancel") { isEditing = false }
                    .buttonStyle(PillButtonStyle())
                    .font(Theme.Typography.pillLabel)
                    .foregroundStyle(Theme.secondaryText)
                Button("Save", action: save)
                    .buttonStyle(PillButtonStyle())
                    .font(Theme.Typography.pillLabel)
                    .foregroundStyle(editedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Theme.tertiaryText : Theme.primaryText)
                    .disabled(editedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            } else {
                ModalHeaderIconButton(systemImage: "pencil", accessibilityLabel: "Edit note", action: beginEditing)
                ModalHeaderIconButton(systemImage: "doc.on.doc", accessibilityLabel: "Copy note", action: copyToClipboard)
                ModalHeaderIconButton(systemImage: "trash", tint: Theme.danger, accessibilityLabel: "Delete note", action: onDelete)
                ModalHeaderIconButton(systemImage: "xmark", accessibilityLabel: "Close", action: onClose)
            }
        } content: {
            if isEditing {
                ScrollView {
                    TextField("Note…", text: $editedText, prompt: Theme.prompt("Note…"), axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(Theme.Typography.modalBody)
                        .foregroundStyle(Theme.primaryText)
                        .focused($isEditorFocused)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                }
                .scrollIndicators(.hidden)
                .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: Theme.rowCornerRadius, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.rowCornerRadius, style: .continuous)
                        .strokeBorder(isEditorFocused ? Theme.cardBorderHover : Theme.cardBorderDefault, lineWidth: 1)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
                .frame(maxHeight: min(Theme.expandedMaxHeight - 80, 320))
                .onAppear { isEditorFocused = true }
            } else {
                ScrollView {
                    Text(note.text)
                        .font(Theme.Typography.modalBody)
                        .foregroundStyle(Theme.primaryText)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 16)
                }
                .frame(maxHeight: min(Theme.expandedMaxHeight - 80, 320))
            }
        }
        .animation(Theme.Motion.springInteractive(reduceMotion: reduceMotion), value: showCopiedConfirmation)
    }

    private func beginEditing() {
        editedText = note.text
        isEditing = true
        isEditorFocused = true
    }

    private func save() {
        let trimmed = editedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        onSave(trimmed)
        isEditing = false
    }

    private func copyToClipboard() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(note.text, forType: .string)

        showCopiedConfirmation = true
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            showCopiedConfirmation = false
        }
    }
}
