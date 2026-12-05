/// The transcription language of the running recording, as the notch offers it.
struct RecordingLanguage: Equatable {
    var languages: [MeetingLanguage]
    var selectedCode: String
    var engineSupportsSelection: Bool

    /// Short enough for a chip: "LT", "EN", or "Auto".
    var shortLabel: String {
        selectedCode.isEmpty ? "Auto" : selectedCode.prefix { $0 != "-" && $0 != "_" }.uppercased()
    }
}
