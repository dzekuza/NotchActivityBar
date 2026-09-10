import Foundation
import Observation

@MainActor
@Observable
final class NotesController {
    private(set) var notes: [NoteItem] = []
    /// Last Apple Notes failure, surfaced next to the note input. Cleared by
    /// the next successful push.
    private(set) var appleNotesError: String?
    private(set) var isAppleNotesSyncEnabled: Bool

    private static let syncDefaultsKey = "AppleNotesSyncEnabled"

    init() {
        isAppleNotesSyncEnabled = UserDefaults.standard.bool(forKey: Self.syncDefaultsKey)
        notes = NotesStore.load().sorted { $0.createdAt > $1.createdAt }
        // An Automation grant can be revoked in System Settings at any time and
        // the app is never told, so a stored "on" that no longer holds would
        // otherwise fail silently on the next note.
        if isAppleNotesSyncEnabled, !AppleNotesBridge.isAuthorized {
            setSyncEnabled(false)
        }
    }

    func add(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let note = NoteItem(text: trimmed)
        notes.insert(note, at: 0)
        persist()
        pushToAppleNotes(note)
    }

    func update(_ note: NoteItem, text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let index = notes.firstIndex(where: { $0.id == note.id }) else { return }
        notes[index].text = trimmed
        persist()
        pushToAppleNotes(notes[index])
    }

    func delete(_ note: NoteItem) {
        // Deliberately local-only: the mirrored note stays in Apple Notes.
        // Clearing this panel's list shouldn't be able to destroy notes the
        // user keeps in a different app.
        notes.removeAll { $0.id == note.id }
        persist()
    }

    func clear() {
        notes.removeAll()
        persist()
    }

    // MARK: - Apple Notes

    /// Turning sync on has to go through the Automation consent prompt first —
    /// flipping the switch and only discovering the denial on the next note
    /// would look like the note simply vanished.
    func toggleAppleNotesSync() {
        guard !isAppleNotesSyncEnabled else {
            setSyncEnabled(false)
            appleNotesError = nil
            return
        }
        guard AppleNotesBridge.isNotesInstalled else {
            appleNotesError = "Apple Notes isn't installed on this Mac."
            return
        }
        Task {
            if await AppleNotesBridge.requestAuthorization() {
                setSyncEnabled(true)
                appleNotesError = nil
            } else {
                setSyncEnabled(false)
                appleNotesError = "Notch Activity Bar isn't allowed to control Notes. Enable it in System Settings › Privacy & Security › Automation."
            }
        }
    }

    private func setSyncEnabled(_ enabled: Bool) {
        isAppleNotesSyncEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: Self.syncDefaultsKey)
    }

    private func pushToAppleNotes(_ note: NoteItem) {
        guard isAppleNotesSyncEnabled else { return }
        Task {
            do {
                if let appleNotesID = note.appleNotesID {
                    try await AppleNotesBridge.updateNote(id: appleNotesID, text: note.text)
                } else {
                    let appleNotesID = try await AppleNotesBridge.createNote(text: note.text)
                    if let index = notes.firstIndex(where: { $0.id == note.id }) {
                        notes[index].appleNotesID = appleNotesID
                        persist()
                    }
                }
                appleNotesError = nil
            } catch {
                appleNotesError = error.localizedDescription
            }
        }
    }

    private func persist() {
        NotesStore.save(notes)
    }
}
