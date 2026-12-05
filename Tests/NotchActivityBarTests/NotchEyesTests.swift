import AppKit
import XCTest
@testable import NotchActivityBar

@MainActor
final class NotchEyesTests: XCTestCase {
    func testEyesTurnTowardThePointer() {
        let anchor = CGPoint(x: 1000, y: 1400)

        let belowLeft = NotchyCompanionView.gaze(from: anchor, to: CGPoint(x: 100, y: 200))
        XCTAssertLessThan(belowLeft.width, -10)
        XCTAssertGreaterThan(belowLeft.height, 3)

        let right = NotchyCompanionView.gaze(from: anchor, to: CGPoint(x: 1300, y: 1400))
        XCTAssertGreaterThan(right.width, 8)
        XCTAssertEqual(right.height, 0, accuracy: 0.001)
    }
}
