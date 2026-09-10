import Foundation

struct NoteItem: Identifiable, Codable, Equatable {
    let id: UUID
    var text: String
    let createdAt: Date
    /// Identifier of the mirrored note in Apple Notes, once it has been pushed
    /// there. `nil` for notes taken while Apple Notes sync was off.
    var appleNotesID: String?

    init(id: UUID = UUID(), text: String, createdAt: Date = Date(), appleNotesID: String? = nil) {
        self.id = id
        self.text = text
        self.createdAt = createdAt
        self.appleNotesID = appleNotesID
    }

    var relativeTime: String {
        RelativeTimeFormatter.short(from: createdAt)
    }
}
