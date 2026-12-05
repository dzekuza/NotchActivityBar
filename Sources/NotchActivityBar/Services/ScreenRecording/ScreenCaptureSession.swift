import AVFoundation
@preconcurrency import ScreenCaptureKit

/// One capture of a screen or window into a movie file.
@available(macOS 15.0, *)
@MainActor
final class ScreenCaptureSession: NSObject, SCStreamDelegate, SCRecordingOutputDelegate {
    struct Options {
        var showsCursor: Bool
        var showsClicks: Bool
        var recordsVoice: Bool
        var microphoneID: String?
    }

    /// The capture ended without `stop()` being called; `nil` when the user
    /// ended it from the system's own sharing menu.
    var onEnded: ((Error?) -> Void)?

    private var stream: SCStream?
    private var recordingOutput: SCRecordingOutput?
    private var isStopping = false
    private let finished = AsyncStream<Void>.makeStream()
    private var clickTracker: ClickTracker?
    private var movieStart = ProcessInfo.processInfo.systemUptime
    private var outputURL: URL?

    func start(filter: SCContentFilter, options: Options, outputURL: URL) async throws {
        let filter = await Self.excludingOwnWindows(from: filter)

        let configuration = SCStreamConfiguration()
        let scale = CGFloat(filter.pointPixelScale)
        // Video encoders require even dimensions.
        configuration.width = max(Int(filter.contentRect.width * scale) / 2 * 2, 2)
        configuration.height = max(Int(filter.contentRect.height * scale) / 2 * 2, 2)
        configuration.minimumFrameInterval = CMTime(value: 1, timescale: 60)
        configuration.queueDepth = 6
        configuration.showsCursor = options.showsCursor
        // Keeps clicks in a window recording lined up with the picture.
        configuration.ignoreShadowsSingleWindow = true
        configuration.captureMicrophone = options.recordsVoice
        configuration.microphoneCaptureDeviceID = options.microphoneID

        let output = SCRecordingOutputConfiguration()
        output.outputURL = outputURL
        output.outputFileType = .mp4
        // H.264 plays everywhere but tops out around 4K.
        output.videoCodecType = configuration.width <= 4096 && configuration.height <= 2304 ? .h264 : .hevc

        let stream = SCStream(filter: filter, configuration: configuration, delegate: self)
        let recordingOutput = SCRecordingOutput(configuration: output, delegate: self)
        try stream.addRecordingOutput(recordingOutput)
        let tracker = options.showsClicks ? ClickTracker(area: CaptureArea(filter: filter)) : nil
        movieStart = ProcessInfo.processInfo.systemUptime
        try await stream.startCapture()
        tracker?.start()
        clickTracker = tracker
        self.outputURL = outputURL
        self.stream = stream
        self.recordingOutput = recordingOutput
    }

    /// Returns once the movie file has been closed and its clicks drawn in.
    func stop() async throws {
        guard !isStopping else { return }
        isStopping = true
        // Throws if the system already stopped the stream; the file is still
        // being finished either way.
        try? await stream?.stopCapture()

        let continuation = finished.continuation
        let timeout = Task {
            try? await Task.sleep(for: .seconds(10))
            continuation.finish()
        }
        for await _ in finished.stream { break }
        timeout.cancel()
        stream = nil
        recordingOutput = nil

        let clicks = clickTracker?.stop(movieStart: movieStart) ?? []
        clickTracker = nil
        if let outputURL {
            try await ClickAnimationRenderer.apply(clicks, to: outputURL)
        }
    }

    /// Keeps the notch itself out of full-screen recordings. Falls back to the
    /// picker's filter on systems that can't tell which display was chosen.
    private static func excludingOwnWindows(from filter: SCContentFilter) async -> SCContentFilter {
        guard #available(macOS 15.2, *),
              filter.style == .display,
              let display = filter.includedDisplays.first,
              let content = try? await SCShareableContent.current
        else { return filter }
        let ownApps = content.applications.filter { $0.processID == ProcessInfo.processInfo.processIdentifier }
        guard !ownApps.isEmpty else { return filter }
        return SCContentFilter(display: display, excludingApplications: ownApps, exceptingWindows: [])
    }

    private func end(with error: Error?) {
        guard !isStopping else { return }
        let nsError = error as NSError?
        let wasUserStop = nsError?.domain == SCStreamErrorDomain && nsError?.code == SCStreamError.Code.userStopped.rawValue
        onEnded?(wasUserStop ? nil : error)
    }

    nonisolated func stream(_ stream: SCStream, didStopWithError error: any Error) {
        Task { @MainActor in self.end(with: error) }
    }

    nonisolated func recordingOutput(_ recordingOutput: SCRecordingOutput, didFailWithError error: any Error) {
        Task { @MainActor in
            self.finished.continuation.yield()
            self.end(with: error)
        }
    }

    nonisolated func recordingOutputDidStartRecording(_ recordingOutput: SCRecordingOutput) {
        let uptime = ProcessInfo.processInfo.systemUptime
        Task { @MainActor in self.movieStart = uptime }
    }

    nonisolated func recordingOutputDidFinishRecording(_ recordingOutput: SCRecordingOutput) {
        Task { @MainActor in self.finished.continuation.yield() }
    }
}
