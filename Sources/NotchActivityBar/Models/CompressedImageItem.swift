import AppKit
import Foundation

enum CompressionPreset: String, CaseIterable, Identifiable {
    case high = "High"
    case balanced = "Balanced"
    case compact = "Compact"

    var id: String { rawValue }

    var quality: Double {
        switch self {
        case .high: 0.85
        case .balanced: 0.70
        case .compact: 0.50
        }
    }
}

enum CompressionOutputFormat: String, CaseIterable, Identifiable {
    case same = "same"
    case webp = "webp"
    case heic = "heic"
    case avif = "avif"
    case jpeg = "jpeg"
    case png = "png"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .same: "Same (keep format & transparency)"
        case .webp: "WebP"
        case .heic: "HEIC"
        case .avif: "AVIF"
        case .jpeg: "JPEG"
        case .png: "PNG (transparent)"
        }
    }
}

@Observable
@MainActor
final class ImageCompressionSettings {
    private enum Keys {
        static let fromJPEG = "imageCompression.fromJPEG"
        static let fromPNG = "imageCompression.fromPNG"
        static let fromOther = "imageCompression.fromOther"
    }

    var fromJPEG: CompressionOutputFormat {
        didSet { UserDefaults.standard.set(fromJPEG.rawValue, forKey: Keys.fromJPEG) }
    }

    var fromPNG: CompressionOutputFormat {
        didSet { UserDefaults.standard.set(fromPNG.rawValue, forKey: Keys.fromPNG) }
    }

    var fromOther: CompressionOutputFormat {
        didSet { UserDefaults.standard.set(fromOther.rawValue, forKey: Keys.fromOther) }
    }

    init() {
        fromJPEG = UserDefaults.standard.string(forKey: Keys.fromJPEG)
            .flatMap(CompressionOutputFormat.init(rawValue:)) ?? .same
        fromPNG = UserDefaults.standard.string(forKey: Keys.fromPNG)
            .flatMap(CompressionOutputFormat.init(rawValue:)) ?? .same
        fromOther = UserDefaults.standard.string(forKey: Keys.fromOther)
            .flatMap(CompressionOutputFormat.init(rawValue:)) ?? .same
    }

    func targetFormat(for sourceExtension: String) -> CompressionOutputFormat {
        switch sourceExtension.lowercased() {
        case "jpg", "jpeg":
            return fromJPEG
        case "png":
            return fromPNG
        default:
            return fromOther
        }
    }
}

struct CompressedImageItem: Identifiable, Equatable {
    enum Status: Equatable {
        case compressing
        case done(outputURL: URL, compressedBytes: Int64)
        case failed(String)
    }

    let id: UUID
    let sourceURL: URL
    let fileName: String
    let originalBytes: Int64
    var thumbnail: NSImage?
    var status: Status

    var savedPercent: Int? {
        guard case .done(_, let compressedBytes) = status, originalBytes > 0 else { return nil }
        let ratio = 1.0 - (Double(compressedBytes) / Double(originalBytes))
        return max(0, Int((ratio * 100).rounded()))
    }

    static func == (lhs: CompressedImageItem, rhs: CompressedImageItem) -> Bool {
        lhs.id == rhs.id && lhs.status == rhs.status
    }
}
