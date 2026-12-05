/// A word of the live transcript, identified by its position so that it keeps
/// its identity while later words arrive.
struct TranscriptWord: Identifiable, Equatable {
    let id: Int
    let text: String

    /// The tail worth laying out; far more than fits in the notch.
    static func latest(in transcript: String, limit: Int = 24) -> [TranscriptWord] {
        let words = transcript.split(whereSeparator: \.isWhitespace)
        let start = max(words.count - limit, 0)
        return words[start...].enumerated().map {
            TranscriptWord(id: start + $0.offset, text: String($0.element))
        }
    }
}
