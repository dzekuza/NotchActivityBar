/// The Live API models used for transcription, in order of preference.
enum GeminiLiveModel: String {
    /// Dedicated transcription: sends guesses while the speaker is still talking.
    case transcribe = "models/gemini-3.5-transcribe-live"
    /// Conversational model, only sends text once the speaker pauses. Used if
    /// the API key can't open the dedicated one.
    case conversational = "models/gemini-3.1-flash-live-preview"

    var fallback: GeminiLiveModel? {
        self == .transcribe ? .conversational : nil
    }
}
