enum AppTab: String, CaseIterable, Identifiable {
    case clipboard = "Clipboard"
    case meetings = "Meetings"
    case notes = "Notes"
    case screenshots = "Screenshots"
    case screenRecording = "Record"
    case compress = "Compress"
    case claudeSessions = "Claude"

    var id: String { rawValue }
}
