import AppKit
import XCTest
@testable import NotchActivityBar

@MainActor
final class ImageCompressorTests: XCTestCase {
    func testOverwriteKeepsPNGFilesInPlace() async throws {
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: folder) }

        let names = ["plain.png", "UPPER.PNG", "semi;colon.png", "with space.png"]
        let png = try makePNG()
        // Round-trip through the data representation, as a Finder drop does.
        let urls = try names.map { name in
            let path = folder.appendingPathComponent(name).path
            XCTAssertTrue(fm.createFile(atPath: path, contents: png))
            return try XCTUnwrap(
                URL(dataRepresentation: NSURL(fileURLWithPath: path).dataRepresentation, relativeTo: nil)
            )
        }

        let controller = ImageCompressorController()
        controller.overwriteOriginals = true
        controller.settings.fromPNG = .same
        controller.compressURLs(urls)

        for _ in 0..<200 where controller.items.contains(where: { $0.status == .compressing }) {
            try await Task.sleep(for: .milliseconds(50))
        }

        XCTAssertEqual(try fm.contentsOfDirectory(atPath: folder.path).sorted(), names.sorted())
    }

    private func makePNG() throws -> Data {
        let bitmap = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 64, pixelsHigh: 64,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ))
        return try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
    }
}
