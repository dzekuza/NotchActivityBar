import Foundation

/// Screen recordings live as ordinary movie files in ~/Movies, so they stay
/// usable without the app.
enum ScreenRecordingStore {
    static var folder: URL {
        URL.moviesDirectory.appending(path: "Notch Recordings", directoryHint: .isDirectory)
    }

    static func newRecordingURL(at date: Date = Date(), in folder: URL = folder) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        let name = "Screen Recording \(formatter.string(from: date))"
        var url = folder.appending(path: "\(name).mp4")
        var counter = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = folder.appending(path: "\(name) \(counter).mp4")
            counter += 1
        }
        return url
    }

    /// Newest first.
    static func load(from folder: URL = folder) -> [ScreenRecording] {
        let keys: Set<URLResourceKey> = [.creationDateKey, .fileSizeKey]
        let files = (try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: Array(keys),
            options: .skipsHiddenFiles
        )) ?? []
        return files
            .filter { ["mp4", "mov"].contains($0.pathExtension.lowercased()) }
            .map { url in
                let values = try? url.resourceValues(forKeys: keys)
                return ScreenRecording(
                    url: url,
                    createdAt: values?.creationDate ?? .distantPast,
                    bytes: Int64(values?.fileSize ?? 0)
                )
            }
            .sorted { $0.createdAt > $1.createdAt }
    }
}
