@preconcurrency import AppKit
import Darwin
import Observation
@preconcurrency import QuickLookThumbnailing
import os

private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "NotchActivityBar", category: "Screenshots")

@MainActor
@Observable
final class ScreenshotMonitor: NSObject {
    private(set) var items: [ScreenshotItem] = []
    private(set) var extractionStates: [URL: ScreenshotExtractionState] = [:]
    var onNewItem: ((ScreenshotItem) -> Void)?

    private let query = NSMetadataQuery()
    private let historyLimit = 12
    private var manuallyDeletedURLs: Set<URL> = []
    private var hasFinishedInitialGather = false
    private var folderWatchSources: [DispatchSourceFileSystemObject] = []

    func start() {
        query.predicate = NSPredicate(format: "kMDItemIsScreenCapture == 1")
        query.searchScopes = [NSMetadataQueryUserHomeScope]
        query.sortDescriptors = [NSSortDescriptor(key: NSMetadataItemFSContentChangeDateKey, ascending: false)]

        NotificationCenter.default.addObserver(
            self, selector: #selector(handleQueryUpdate),
            name: .NSMetadataQueryDidFinishGathering, object: query
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(handleQueryUpdate),
            name: .NSMetadataQueryDidUpdate, object: query
        )
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(handleScreenCapturePreferencesChanged),
            name: Notification.Name("com.apple.screencapture.updateLocation"), object: nil
        )
        // The list only ever shows *today's* captures, so yesterday's have to
        // be dropped when the day rolls over under a long-running app —
        // otherwise the tab keeps showing (and counting) stale shots forever.
        NotificationCenter.default.addObserver(
            self, selector: #selector(handleDayChanged),
            name: .NSCalendarDayChanged, object: nil
        )

        query.start()
        requestProtectedFolderAccessIfNeeded()
        startFolderWatchFallback()
    }

    /// `NSMetadataQuery`/Spotlight is the primary detection path, but it can
    /// miss files indefinitely if Spotlight indexing is disabled for the
    /// volume/folder (Spotlight Privacy pane) or if iCloud Desktop & Documents
    /// sync delays/relocates the file — independent of TCC folder access being
    /// granted. As a fallback that doesn't depend on Spotlight at all, watch
    /// the candidate folders directly for writes and pick up any new file the
    /// `screencapture` tool has tagged with its own xattr.
    private func startFolderWatchFallback() {
        for source in folderWatchSources { source.cancel() }
        folderWatchSources.removeAll()

        for folder in screenshotCandidateFolders() {
            let fd = open(folder.path, O_EVTONLY)
            guard fd >= 0 else { continue }
            let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: .main)
            source.setEventHandler { [weak self] in
                Task { @MainActor in self?.scanForMissedScreenshots(in: folder) }
            }
            source.setCancelHandler { close(fd) }
            source.resume()
            folderWatchSources.append(source)
        }
    }

    private func screenshotCandidateFolders() -> [URL] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        var candidates = [
            home.appendingPathComponent("Desktop"),
            home.appendingPathComponent("Documents"),
            home.appendingPathComponent("Downloads"),
        ]
        if let configuredPath = CFPreferencesCopyAppValue(
            "location" as CFString, "com.apple.screencapture" as CFString
        ) as? String {
            candidates.append(URL(fileURLWithPath: (configuredPath as NSString).expandingTildeInPath))
        }
        return candidates
    }

    private func scanForMissedScreenshots(in folder: URL) {
        guard let entries = try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]
        ) else { return }

        let known = Set(items.map(\.url)).union(manuallyDeletedURLs)
        let candidates: [(url: URL, date: Date)] = entries.compactMap { url in
            guard !known.contains(url), Self.isScreenCaptureFile(url) else { return nil }
            let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? Date()
            guard Self.isFromToday(date) else { return nil }
            return (url, date)
        }.sorted { $0.date > $1.date }

        for (url, date) in candidates {
            let item = ScreenshotItem(id: url, url: url, appName: appName(for: url), capturedAt: date, thumbnail: nil)

            items.insert(item, at: 0)
            items = Array(items.prefix(historyLimit))
            loadThumbnails(for: [item])
            if hasFinishedInitialGather {
                log.notice("New screenshot detected: \(url.lastPathComponent, privacy: .public)")
                onNewItem?(item)
            }
        }
    }

    @objc private func handleDayChanged(_ notification: Notification) {
        Task { @MainActor in
            self.items.removeAll { !Self.isFromToday($0.capturedAt) }
        }
    }

    /// The Screenshots tab is a "what did I just capture" surface, not an
    /// archive: Spotlight happily returns every screenshot ever taken, which
    /// pinned the tab (and its count badge) to a constant `historyLimit`
    /// entries of months-old files. Scoping to the current day is what the
    /// empty state has always promised.
    private static func isFromToday(_ date: Date) -> Bool {
        Calendar.current.isDateInToday(date)
    }

    /// `screencapture` tags every file it writes with this xattr regardless of
    /// whether Spotlight ever indexes it, so reading it directly is a reliable,
    /// Spotlight-independent way to confirm a file is really a screenshot (as
    /// opposed to any other file dropped into a watched folder).
    private static func isScreenCaptureFile(_ url: URL) -> Bool {
        let name = "com.apple.metadata:kMDItemIsScreenCapture"
        let size = getxattr(url.path, name, nil, 0, 0, 0)
        guard size > 0 else { return false }
        var buffer = [UInt8](repeating: 0, count: size)
        guard getxattr(url.path, name, &buffer, size, 0, 0) > 0 else { return false }
        let value = try? PropertyListSerialization.propertyList(from: Data(buffer), options: [], format: nil)
        return (value as? Bool) ?? (value as? NSNumber)?.boolValue ?? false
    }

    /// The user can retarget the screenshot save folder at any time (System
    /// Settings, the Screenshot app's Options menu, or `defaults write
    /// com.apple.screencapture location ...`) while the app keeps running.
    /// Without re-warming, the newly configured folder's contents stay
    /// invisible to Spotlight for this app with no visible failure.
    @objc private func handleScreenCapturePreferencesChanged(_ notification: Notification) {
        requestProtectedFolderAccessIfNeeded()
        startFolderWatchFallback()
    }

    /// Screenshots default-save to ~/Desktop, but users can retarget the location
    /// (`defaults write com.apple.screencapture location ...`, or the Screenshot app's
    /// Options menu) to somewhere else — often ~/Documents, ~/Downloads, or a custom
    /// folder. Desktop/Documents/Downloads are all TCC-protected: Spotlight silently
    /// omits their contents from query results for any app that hasn't been granted
    /// access, with no prompt shown. As with mic/camera/speech (see PermissionPrompt),
    /// this accessory app has no key window to attach that consent alert to, so the
    /// very first protected-folder read must happen while briefly promoted to a
    /// regular, active app. We warm all of the standard protected folders plus
    /// whatever custom location is currently configured.
    private func requestProtectedFolderAccessIfNeeded() {
        let candidates = screenshotCandidateFolders()
        PermissionPrompt.activate()
        Task.detached(priority: .utility) {
            for url in candidates {
                _ = try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)
            }
            await MainActor.run { PermissionPrompt.restore() }
        }
    }

    func stop() {
        query.stop()
        NotificationCenter.default.removeObserver(self)
        DistributedNotificationCenter.default().removeObserver(self)
        for source in folderWatchSources { source.cancel() }
        folderWatchSources.removeAll()
    }

    func delete(_ item: ScreenshotItem) {
        manuallyDeletedURLs.insert(item.url)
        items.removeAll { $0.id == item.id }
        do {
            try FileManager.default.trashItem(at: item.url, resultingItemURL: nil)
        } catch {
            NSLog("ScreenshotMonitor: failed to trash \(item.url.path) — \(error.localizedDescription)")
        }
    }

    /// Extracts verbatim text (and any links found in it) from a screenshot
    /// via Gemini vision. Results are cached per-URL for the lifetime of the
    /// app so reopening the same screenshot's detail overlay doesn't re-spend
    /// an API call.
    func extractText(for item: ScreenshotItem, apiKey: String) {
        guard extractionStates[item.url] != .loading else { return }
        extractionStates[item.url] = .loading
        let url = item.url

        Task {
            do {
                let imageData = try await Task.detached(priority: .utility) { try Data(contentsOf: url) }.value
                let rawText = try await GeminiVisionService.extractText(imageData: imageData, apiKey: apiKey)
                let links = Self.detectLinks(in: rawText)
                self.extractionStates[url] = .success(text: rawText, links: links)
            } catch {
                self.extractionStates[url] = .failure(error.localizedDescription)
            }
        }
    }

    static func detectLinks(in text: String) -> [URL] {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return [] }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return detector.matches(in: text, range: range).compactMap(\.url)
    }

    @objc private func handleQueryUpdate(_ notification: Notification) {
        query.disableUpdates()
        defer { query.enableUpdates() }

        let isInitialGather = notification.name == .NSMetadataQueryDidFinishGathering && !hasFinishedInitialGather

        let rawResults = (0..<min(query.resultCount, historyLimit * 2)).compactMap { index -> ScreenshotItem? in
            guard let result = query.result(at: index) as? NSMetadataItem,
                  let path = result.value(forAttribute: NSMetadataItemPathKey) as? String
            else { return nil }
            let url = URL(fileURLWithPath: path)
            let date = result.value(forAttribute: NSMetadataItemFSContentChangeDateKey) as? Date ?? Date()
            guard Self.isFromToday(date) else { return nil }
            return ScreenshotItem(id: url, url: url, appName: appName(for: url), capturedAt: date, thumbnail: nil)
        }

        Task { @MainActor in
            self.manuallyDeletedURLs.formIntersection(Set(rawResults.map(\.url)))
            let filtered = rawResults.filter { !self.manuallyDeletedURLs.contains($0.url) }
            let previousURLs = Set(self.items.map(\.url))
            let newlyAdded = filtered.filter { !previousURLs.contains($0.url) }

            self.items = Array(filtered.prefix(self.historyLimit))
            self.loadThumbnails(for: self.items)

            if isInitialGather {
                self.hasFinishedInitialGather = true
            } else if self.hasFinishedInitialGather, let latest = newlyAdded.first {
                self.onNewItem?(latest)
            }
        }
    }

    private func appName(for url: URL) -> String {
        let name = url.deletingPathExtension().lastPathComponent
        if let range = name.range(of: " at ") {
            return String(name[..<range.lowerBound]).replacingOccurrences(of: "Screenshot ", with: "Screenshot")
        }
        return "Screenshot"
    }

    private func loadThumbnails(for screenshots: [ScreenshotItem]) {
        let generator = QLThumbnailGenerator.shared
        // Callers like `handleQueryUpdate` re-pass the entire `items` array on
        // every update; skip items that already have a thumbnail to avoid
        // re-requesting (and re-decoding) the same image repeatedly.
        for screenshot in screenshots where screenshot.thumbnail == nil {
            let request = QLThumbnailGenerator.Request(
                fileAt: screenshot.url,
                size: CGSize(width: 240, height: 152),
                scale: 2,
                representationTypes: .thumbnail
            )
            generator.generateBestRepresentation(for: request) { [weak self] representation, error in
                guard let self else { return }
                guard let representation else {
                    if let error {
                        log.error("Thumbnail generation failed for \(screenshot.url.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)")
                    }
                    return
                }
                Task { @MainActor in
                    guard let index = self.items.firstIndex(where: { $0.id == screenshot.id }) else { return }
                    self.items[index].thumbnail = representation.nsImage
                }
            }
        }
    }
}
