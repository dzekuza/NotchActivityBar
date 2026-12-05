import XCTest
@testable import NotchActivityBar

@MainActor
final class TranscriptMarqueeTests: XCTestCase {
    func testWindowKeepsNewestWordsAndMovesInSteps() {
        XCTAssertEqual(TranscriptMarquee.window(of: " labas \n rytas ").text, "labas rytas")

        let long = String(repeating: "a", count: 450) + " end"
        let window = TranscriptMarquee.window(of: long)
        XCTAssertEqual(window.start, 200)
        XCTAssertTrue(window.text.hasSuffix("end"))
        XCTAssertEqual(TranscriptMarquee.window(of: long + " more").start, window.start)
    }
}
