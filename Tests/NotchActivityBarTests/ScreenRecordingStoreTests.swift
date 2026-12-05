import XCTest
@testable import NotchActivityBar

final class ScreenRecordingStoreTests: XCTestCase {
    func testNewNamesNeverClobberAndOnlyMoviesAreListed() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let date = Date(timeIntervalSince1970: 0)

        let first = try ScreenRecordingStore.newRecordingURL(at: date, in: folder)
        XCTAssertTrue(FileManager.default.createFile(atPath: first.path, contents: Data([1])))
        let second = try ScreenRecordingStore.newRecordingURL(at: date, in: folder)
        XCTAssertNotEqual(first, second)
        XCTAssertTrue(FileManager.default.createFile(atPath: folder.appending(path: "notes.txt").path, contents: Data()))

        XCTAssertEqual(ScreenRecordingStore.load(from: folder).map(\.url.lastPathComponent), [first.lastPathComponent])
    }
}
