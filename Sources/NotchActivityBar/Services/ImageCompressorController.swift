import AppKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

@Observable
@MainActor
final class ImageCompressorController {
    private(set) var items: [CompressedImageItem] = []
    let settings = ImageCompressionSettings()
    var preset: CompressionPreset = .balanced
    var overwriteOriginals = true

    private nonisolated static let supportedExtensions: Set<String> = [
        "png", "jpg", "jpeg", "heic", "heif", "webp", "tiff", "tif", "bmp",
    ]

    var totalSavedBytes: Int64 {
        items.reduce(0) { sum, item in
            guard case .done(_, let compressed) = item.status else { return sum }
            return sum + max(0, item.originalBytes - compressed)
        }
    }

    func clear() {
        items.removeAll()
    }

    func remove(_ item: CompressedImageItem) {
        items.removeAll { $0.id == item.id }
    }

    func compressDroppedProviders(_ providers: [NSItemProvider]) {
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                let url: URL?
                if let data = item as? Data {
                    url = URL(dataRepresentation: data, relativeTo: nil)
                } else if let direct = item as? URL {
                    url = direct
                } else {
                    url = nil
                }
                guard let url else { return }
                Task { @MainActor in
                    self.compressURLs([url])
                }
            }
        }
    }

    func compressURLs(_ urls: [URL]) {
        let imageURLs = Self.expandImageURLs(from: urls)
        guard !imageURLs.isEmpty else { return }

        let quality = preset.quality
        let overwrite = overwriteOriginals

        for url in imageURLs {
            let fileSize = Self.fileSize(at: url)
            let outputFormat = settings.targetFormat(for: url.pathExtension)
            let itemID = UUID()
            let item = CompressedImageItem(
                id: itemID,
                sourceURL: url,
                fileName: url.lastPathComponent,
                originalBytes: fileSize,
                thumbnail: Self.makeThumbnail(for: url),
                status: .compressing
            )
            items.insert(item, at: 0)

            Task.detached(priority: .userInitiated) {
                let result = Self.compressImage(
                    at: url,
                    outputFormat: outputFormat,
                    quality: quality,
                    overwrite: overwrite
                )
                await MainActor.run { [weak self] in
                    guard let self,
                          let index = self.items.firstIndex(where: { $0.id == itemID }) else { return }
                    switch result {
                    case .success(let output):
                        self.items[index].status = .done(
                            outputURL: output.url,
                            compressedBytes: output.bytes
                        )
                    case .failure(let error):
                        self.items[index].status = .failed(error.localizedDescription)
                    }
                }
            }
        }
    }

    // MARK: - Helpers

    private nonisolated static func expandImageURLs(from urls: [URL]) -> [URL] {
        var result: [URL] = []
        let fm = FileManager.default

        for url in urls {
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { continue }
            if isDir.boolValue {
                if let children = try? fm.contentsOfDirectory(
                    at: url,
                    includingPropertiesForKeys: [.isRegularFileKey],
                    options: [.skipsHiddenFiles]
                ) {
                    for child in children where isSupportedImage(child) {
                        result.append(child)
                    }
                }
            } else if isSupportedImage(url) {
                result.append(url)
            }
        }
        return result
    }

    private nonisolated static func isSupportedImage(_ url: URL) -> Bool {
        supportedExtensions.contains(url.pathExtension.lowercased())
    }

    private nonisolated static func fileSize(at url: URL) -> Int64 {
        let values = try? url.resourceValues(forKeys: [.fileSizeKey])
        return Int64(values?.fileSize ?? 0)
    }

    private nonisolated static func makeThumbnail(for url: URL) -> NSImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 160,
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
    }

    private enum CompressionError: LocalizedError {
        case unreadableImage
        case destinationCreationFailed
        case writeFailed
        case webpEncoderMissing

        var errorDescription: String? {
            switch self {
            case .unreadableImage: "Couldn't decode image"
            case .destinationCreationFailed: "Couldn't create output file"
            case .writeFailed: "Failed to write compressed image"
            case .webpEncoderMissing: "Install webp (brew install webp) for WebP output"
            }
        }
    }

    private nonisolated static func resolveFormat(
        sourceExtension: String,
        requested: CompressionOutputFormat
    ) -> CompressionOutputFormat {
        guard requested == .same else { return requested }
        switch sourceExtension.lowercased() {
        case "jpg", "jpeg": return .jpeg
        case "png": return .png
        case "heic", "heif": return .heic
        case "webp": return .webp
        case "avif": return .avif
        default: return .jpeg
        }
    }

    private nonisolated static func compressImage(
        at sourceURL: URL,
        outputFormat: CompressionOutputFormat,
        quality: Double,
        overwrite: Bool
    ) -> Result<(url: URL, bytes: Int64), CompressionError> {
        let ext = sourceURL.pathExtension.lowercased()
        let resolved = resolveFormat(sourceExtension: ext, requested: outputFormat)

        let targetExtension: String
        switch resolved {
        case .same, .jpeg: targetExtension = "jpg"
        case .png: targetExtension = "png"
        case .heic: targetExtension = "heic"
        case .avif: targetExtension = "avif"
        case .webp: targetExtension = "webp"
        }

        let destinationURL = outputURL(
            for: sourceURL,
            targetExtension: targetExtension,
            overwrite: overwrite
        )

        let tempURL = destinationURL
            .deletingLastPathComponent()
            .appendingPathComponent(".\(UUID().uuidString).\(targetExtension)")

        if resolved == .webp {
            guard writeWebP(from: sourceURL, to: tempURL, quality: quality) else {
                try? FileManager.default.removeItem(at: tempURL)
                return .failure(findCWebP() == nil ? .webpEncoderMissing : .writeFailed)
            }
        } else {
            guard let source = CGImageSourceCreateWithURL(sourceURL as CFURL, nil),
                  let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
                return .failure(.unreadableImage)
            }

            let targetType: UTType
            switch resolved {
            case .heic: targetType = .heic
            case .avif: targetType = UTType("public.avif") ?? .heic
            case .png: targetType = .png
            case .jpeg, .same, .webp: targetType = .jpeg
            }

            guard let destination = CGImageDestinationCreateWithURL(
                tempURL as CFURL,
                targetType.identifier as CFString,
                1,
                nil
            ) else {
                return .failure(.destinationCreationFailed)
            }

            let properties: [CFString: Any] = [
                kCGImageDestinationLossyCompressionQuality: quality,
            ]
            CGImageDestinationAddImage(destination, cgImage, properties as CFDictionary)

            guard CGImageDestinationFinalize(destination) else {
                try? FileManager.default.removeItem(at: tempURL)
                return .failure(.writeFailed)
            }
        }

        do {
            let fm = FileManager.default
            // If keeping same format in-place and re-encoding didn't shrink (e.g. already-optimized PNG),
            // keep the original file untouched rather than growing it.
            let originalBytes = fileSize(at: sourceURL)
            let tempBytes = fileSize(at: tempURL)
            if overwrite && destinationURL == sourceURL && tempBytes >= originalBytes {
                try? fm.removeItem(at: tempURL)
                return .success((sourceURL, originalBytes))
            }

            if fm.fileExists(atPath: destinationURL.path) {
                _ = try fm.replaceItemAt(destinationURL, withItemAt: tempURL)
            } else {
                try fm.moveItem(at: tempURL, to: destinationURL)
            }
            if overwrite && destinationURL != sourceURL {
                try? fm.removeItem(at: sourceURL)
            }
            let bytes = fileSize(at: destinationURL)
            return .success((destinationURL, bytes))
        } catch {
            try? FileManager.default.removeItem(at: tempURL)
            return .failure(.writeFailed)
        }
    }

    private nonisolated static func findCWebP() -> String? {
        let candidates = ["/opt/homebrew/bin/cwebp", "/usr/local/bin/cwebp"]
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    private nonisolated static func writeWebP(from sourceURL: URL, to destinationURL: URL, quality: Double) -> Bool {
        guard let cwebpPath = findCWebP() else { return false }

        // cwebp directly accepts PNG, JPEG, TIFF, and WebP; for HEIC/BMP/etc.,
        // decode via ImageIO into a temporary PNG first so transparency is preserved.
        let ext = sourceURL.pathExtension.lowercased()
        let directInputs: Set<String> = ["png", "jpg", "jpeg", "tiff", "tif", "webp"]
        var inputForCWebP = sourceURL
        var tempPNG: URL?

        if !directInputs.contains(ext) {
            guard let source = CGImageSourceCreateWithURL(sourceURL as CFURL, nil),
                  let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
                return false
            }
            let pngURL = destinationURL
                .deletingLastPathComponent()
                .appendingPathComponent(".\(UUID().uuidString).png")
            guard let dest = CGImageDestinationCreateWithURL(pngURL as CFURL, UTType.png.identifier as CFString, 1, nil) else {
                return false
            }
            CGImageDestinationAddImage(dest, cgImage, nil)
            guard CGImageDestinationFinalize(dest) else {
                try? FileManager.default.removeItem(at: pngURL)
                return false
            }
            inputForCWebP = pngURL
            tempPNG = pngURL
        }

        defer {
            if let tempPNG { try? FileManager.default.removeItem(at: tempPNG) }
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: cwebpPath)
        process.arguments = [
            "-quiet",
            "-q", "\(Int((quality * 100).rounded()))",
            inputForCWebP.path,
            "-o", destinationURL.path,
        ]
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            return false
        }
    }

    private nonisolated static func outputURL(
        for sourceURL: URL,
        targetExtension: String,
        overwrite: Bool
    ) -> URL {
        // Overwriting in the same format must return the source URL itself. A rebuilt
        // path can differ as a URL (`.PNG` vs `.png`, `;` encoding) while naming the
        // same file on disk, and the "remove the old original" step would then delete
        // the compressed result.
        let sourceFormat = resolveFormat(sourceExtension: sourceURL.pathExtension, requested: .same)
        let targetFormat = resolveFormat(sourceExtension: targetExtension, requested: .same)
        let isKnownSource = ["jpg", "jpeg", "png", "heic", "heif", "webp"]
            .contains(sourceURL.pathExtension.lowercased())
        if overwrite && isKnownSource && sourceFormat == targetFormat {
            return sourceURL
        }

        let folder = sourceURL.deletingLastPathComponent()
        let stem = sourceURL.deletingPathExtension().lastPathComponent
        let baseName = overwrite ? stem : "\(stem)-compressed"

        // Never clobber a different file that already has the output name.
        let fm = FileManager.default
        var candidate = folder.appendingPathComponent("\(baseName).\(targetExtension)")
        var counter = 2
        while fm.fileExists(atPath: candidate.path) {
            candidate = folder.appendingPathComponent("\(baseName)-\(counter).\(targetExtension)")
            counter += 1
        }
        return candidate
    }
}
