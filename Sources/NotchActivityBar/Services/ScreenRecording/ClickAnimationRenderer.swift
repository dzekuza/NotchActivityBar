import AppKit
@preconcurrency import AVFoundation
import CoreImage

/// Draws a ripple under each recorded click and rewrites the movie. macOS's own
/// click circle lands away from the pointer, so the clicks are drawn here.
enum ClickAnimationRenderer {
    static let duration: TimeInterval = 0.45

    enum RenderError: LocalizedError {
        case exportUnavailable

        var errorDescription: String? { "This movie can't be re-encoded" }
    }

    /// How far a ripple has grown (screen points) and how visible it is,
    /// `age` seconds after its click.
    static func ripple(age: TimeInterval) -> (radius: CGFloat, opacity: CGFloat)? {
        guard age >= 0, age < duration else { return nil }
        let progress = CGFloat(age / duration)
        let eased = 1 - pow(1 - progress, 3)
        return (8 + 18 * eased, 1 - progress * progress)
    }

    /// Replaces the movie at `url`, leaving it untouched if anything fails.
    static func apply(_ clicks: [RecordedClick], to url: URL) async throws {
        guard !clicks.isEmpty else { return }
        let asset = AVURLAsset(url: url)
        let artwork = rippleArtwork()

        let composition = try await AVMutableVideoComposition.videoComposition(with: asset) { request in
            let frame = request.sourceImage
            let time = request.compositionTime.seconds
            var output = frame
            for click in clicks {
                guard let state = ripple(age: time - click.time) else { continue }
                let radius = state.radius * frame.extent.width / click.captureWidth
                let scale = radius * 2 / artwork.extent.width
                let center = CGPoint(
                    x: frame.extent.minX + click.position.x * frame.extent.width,
                    y: frame.extent.minY + click.position.y * frame.extent.height
                )
                output = artwork
                    .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
                    .transformed(by: CGAffineTransform(translationX: center.x - radius, y: center.y - radius))
                    .applyingFilter("CIColorMatrix", parameters: [
                        "inputAVector": CIVector(x: 0, y: 0, z: 0, w: state.opacity),
                    ])
                    .composited(over: output)
            }
            request.finish(with: output.cropped(to: frame.extent), context: nil)
        }
        // The source only has frames where the screen changed.
        composition.frameDuration = CMTime(value: 1, timescale: 60)

        let size = composition.renderSize
        let preset = size.width <= 4096 && size.height <= 2304
            ? AVAssetExportPresetHighestQuality
            : AVAssetExportPresetHEVCHighestQuality
        guard let export = AVAssetExportSession(asset: asset, presetName: preset) else {
            throw RenderError.exportUnavailable
        }
        export.videoComposition = composition

        let temporary = url.deletingLastPathComponent().appending(path: ".\(UUID().uuidString).mp4")
        defer { try? FileManager.default.removeItem(at: temporary) }
        if #available(macOS 15.0, *) {
            try await export.export(to: temporary, as: .mp4)
        } else {
            throw RenderError.exportUnavailable
        }
        _ = try FileManager.default.replaceItemAt(url, withItemAt: temporary)
    }

    /// A soft disc with a ring, white-edged so it reads on dark and light.
    private static func rippleArtwork() -> CIImage {
        let side: CGFloat = 256
        let size = CGSize(width: side, height: side)
        guard let context = CGContext(
            data: nil, width: Int(side), height: Int(side), bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return CIImage.empty() }
        let bounds = CGRect(origin: .zero, size: size)
        context.setFillColor(Theme.ClickRipple.fill)
        context.fillEllipse(in: bounds.insetBy(dx: 12, dy: 12))
        context.setStrokeColor(Theme.ClickRipple.halo)
        context.setLineWidth(22)
        context.strokeEllipse(in: bounds.insetBy(dx: 12, dy: 12))
        context.setStrokeColor(Theme.ClickRipple.ring)
        context.setLineWidth(12)
        context.strokeEllipse(in: bounds.insetBy(dx: 12, dy: 12))
        return context.makeImage().map { CIImage(cgImage: $0) } ?? CIImage.empty()
    }
}
