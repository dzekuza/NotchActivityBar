import Foundation

/// The sidebar entries of the settings window.
enum SettingsPane: String, CaseIterable, Identifiable {
    case general = "General"
    case appearance = "Appearance"
    case recording = "Recording"
    case transcription = "Transcription & AI"
    case compression = "Compression"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .general: "gearshape"
        case .appearance: "paintpalette"
        case .recording: "mic"
        case .transcription: "text.bubble"
        case .compression: "photo.stack"
        }
    }
}
