import XCTest
@testable import NotchActivityBar

final class TranscriptMarqueeTests: XCTestCase {
    func testWordsKeepTheirIdentityAsMoreArrive() {
        XCTAssertEqual(TranscriptWord.latest(in: " labas \n rytas ").map(\.text), ["labas", "rytas"])

        let words = TranscriptWord.latest(in: "a b c d", limit: 3)
        XCTAssertEqual(words.map(\.id), [1, 2, 3])
        XCTAssertEqual(TranscriptWord.latest(in: "a b c d e", limit: 3).first, words[1])
    }

    func testInterimGuessIsReplacedUntilSettled() {
        var transcript = LiveTranscriptAccumulator()
        transcript.updateInterim("lab")
        transcript.updateInterim("labas ry")
        XCTAssertEqual(transcript.text, "labas ry")

        transcript.appendSegment("Labas rytas.")
        transcript.updateInterim("kaip")
        XCTAssertEqual(transcript.text, "Labas rytas. kaip")

        transcript.settleInterim()
        transcript.settleInterim()
        XCTAssertEqual(transcript.text, "Labas rytas. kaip")

        transcript.appendDelta(" sekasi")
        XCTAssertEqual(transcript.text, "Labas rytas. kaip sekasi")
    }
}
