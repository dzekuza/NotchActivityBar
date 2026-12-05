import Foundation

/// A finished screen recording on disk.
struct ScreenRecording: Identifiable, Equatable, Sendable {
    let url: URL
    let createdAt: Date
    let bytes: Int64

    var id: URL { url }
}

/// What the user is asked to pick.
enum ScreenRecordingTarget {
    case screen
    case window
}
