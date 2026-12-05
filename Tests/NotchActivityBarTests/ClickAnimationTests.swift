import AVFoundation
import CoreVideo
import XCTest
@testable import NotchActivityBar

final class ClickAnimationTests: XCTestCase {
    func testClickPositionsAreRelativeToTheCapturedArea() {
        let area = CGRect(x: 100, y: 50, width: 400, height: 200)
        XCTAssertEqual(RecordedClick(at: CGPoint(x: 200, y: 200), in: area, time: 1)?.position, CGPoint(x: 0.25, y: 0.75))
        XCTAssertNil(RecordedClick(at: CGPoint(x: 20, y: 20), in: area, time: 1))
    }

    func testRippleIsDrawnAtTheClickAndNowhereElse() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).mp4")
        defer { try? FileManager.default.removeItem(at: url) }
        try await writeGrayMovie(to: url, width: 640, height: 400)

        // A quarter in from the left, three quarters up.
        let click = try XCTUnwrap(RecordedClick(
            at: CGPoint(x: 160, y: 300), in: CGRect(x: 0, y: 0, width: 640, height: 400), time: 0.3
        ))
        try await ClickAnimationRenderer.apply([click], to: url)

        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        let image = try await generator.image(at: CMTime(seconds: 0.4, preferredTimescale: 600)).image

        // Image rows count from the top.
        XCTAssertGreaterThan(try blueness(of: image, x: 160, y: 100), 20)
        XCTAssertLessThan(try blueness(of: image, x: 480, y: 300), 8)
    }

    private func blueness(of image: CGImage, x: Int, y: Int) throws -> Int {
        var pixel = [UInt8](repeating: 0, count: 4)
        let crop = try XCTUnwrap(image.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)))
        let context = try XCTUnwrap(CGContext(
            data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.draw(crop, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return Int(pixel[2]) - Int(pixel[0])
    }

    private func writeGrayMovie(to url: URL, width: Int, height: Int) async throws {
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height,
        ])
        writer.add(input)
        XCTAssertTrue(writer.startWriting())
        writer.startSession(atSourceTime: .zero)

        var buffer: CVPixelBuffer?
        CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_32BGRA, nil, &buffer)
        let pixels = try XCTUnwrap(buffer)
        CVPixelBufferLockBaseAddress(pixels, [])
        memset(CVPixelBufferGetBaseAddress(pixels), 128, CVPixelBufferGetDataSize(pixels))
        CVPixelBufferUnlockBaseAddress(pixels, [])

        for frame in 0..<30 {
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(5)) }
            XCTAssertTrue(adaptor.append(pixels, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: 30)))
        }
        input.markAsFinished()
        await writer.finishWriting()
    }
}
