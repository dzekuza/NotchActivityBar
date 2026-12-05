import Foundation

/// Text from a streaming recognizer: what is settled, plus the current guess
/// for the words still being spoken.
struct LiveTranscriptAccumulator: Equatable {
    private(set) var settled = ""
    private(set) var interim = ""

    var text: String { Self.join(settled, interim) }

    /// A fragment that continues the settled text exactly as sent.
    mutating func appendDelta(_ fragment: String) {
        settled += fragment
        interim = ""
    }

    /// A finished segment, replacing the guess made for it.
    mutating func appendSegment(_ segment: String) {
        settled = Self.join(settled, segment)
        interim = ""
    }

    /// Each guess replaces the previous one.
    mutating func updateInterim(_ guess: String) {
        interim = guess
    }

    /// Keeps the guess when no final version of it can arrive any more.
    mutating func settleInterim() {
        appendSegment(interim)
    }

    private static func join(_ head: String, _ tail: String) -> String {
        guard !head.isEmpty, !tail.isEmpty else { return head + tail }
        let isSeparated = head.last?.isWhitespace == true || tail.first?.isWhitespace == true
        return isSeparated ? head + tail : head + " " + tail
    }
}
