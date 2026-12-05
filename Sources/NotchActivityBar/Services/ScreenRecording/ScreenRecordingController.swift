import AVFoundation
import Observation
@preconcurrency import ScreenCaptureKit

@MainActor
@Observable
final class ScreenRecordingController {
    enum Phase: Equatable {
        case idle
        case choosing
        case starting
        case recording(since: Date)
        case saving
    }

    static var isSupported: Bool {
        if #available(macOS 15.0, *) { true } else { false }
    }

    private(set) var phase: Phase = .idle {
        didSet {
            if phase != oldValue { onPhaseChange?() }
        }
    }
    private(set) var recordings: [ScreenRecording] = []
    private(set) var lastError: String?

    var recordsVoice: Bool { didSet { defaults.set(recordsVoice, forKey: Keys.voice) } }
    var showsCursor: Bool { didSet { defaults.set(showsCursor, forKey: Keys.cursor) } }
    var showsClicks: Bool { didSet { defaults.set(showsClicks, forKey: Keys.clicks) } }

    @ObservationIgnored var onPhaseChange: (() -> Void)?
    /// Fired around a recording that opens the microphone, which would
    /// otherwise look like a call starting.
    @ObservationIgnored var onVoiceCaptureChange: ((Bool) -> Void)?

    var recordingStartedAt: Date? {
        if case .recording(let since) = phase { since } else { nil }
    }

    private enum Keys {
        static let voice = "screenRecording.voice"
        static let cursor = "screenRecording.cursor"
        static let clicks = "screenRecording.clicks"
    }

    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored private let picker = ScreenSharePicker()
    /// A `ScreenCaptureSession`, untyped because it needs macOS 15.
    @ObservationIgnored private var activeSession: AnyObject?

    init() {
        recordsVoice = defaults.object(forKey: Keys.voice) as? Bool ?? true
        showsCursor = defaults.object(forKey: Keys.cursor) as? Bool ?? true
        showsClicks = defaults.object(forKey: Keys.clicks) as? Bool ?? true
        reload()
    }

    func reload() {
        recordings = ScreenRecordingStore.load()
    }

    /// Asks what to capture, then starts recording it.
    func record(_ target: ScreenRecordingTarget) {
        guard Self.isSupported, phase == .idle else { return }
        lastError = nil
        phase = .choosing
        picker.pick(target) { [weak self] result in
            guard let self, self.phase == .choosing else { return }
            switch result {
            case .success(let filter?):
                self.phase = .starting
                Task { await self.start(filter) }
            case .success(nil):
                self.phase = .idle
            case .failure(let error):
                self.fail("Couldn't open the screen picker — \(error.localizedDescription)")
            }
        }
    }

    func stop() {
        Task { await stopAndWait() }
    }

    func stopAndWait() async {
        guard #available(macOS 15.0, *), recordingStartedAt != nil,
              let session = activeSession as? ScreenCaptureSession
        else { return }
        phase = .saving
        do {
            try await session.stop()
        } catch {
            lastError = "Saved without click animations — \(error.localizedDescription)"
        }
        finish()
    }

    func moveToTrash(_ recording: ScreenRecording) {
        do {
            try FileManager.default.trashItem(at: recording.url, resultingItemURL: nil)
        } catch {
            lastError = "Couldn't move the recording to the Trash — \(error.localizedDescription)"
        }
        reload()
    }

    private func start(_ filter: SCContentFilter) async {
        guard #available(macOS 15.0, *) else { return }
        let usesVoice = recordsVoice
        if usesVoice {
            let isAllowed = await PermissionPrompt.around { await AVCaptureDevice.requestAccess(for: .audio) }
            guard isAllowed else {
                fail("Microphone access is turned off — allow it in System Settings, or turn off Voice.")
                return
            }
            onVoiceCaptureChange?(true)
        }

        let session = ScreenCaptureSession()
        session.onEnded = { [weak self] error in
            if let error {
                self?.lastError = "Recording stopped — \(error.localizedDescription)"
            }
            self?.stop()
        }
        do {
            let options = ScreenCaptureSession.Options(
                showsCursor: showsCursor,
                showsClicks: showsClicks,
                recordsVoice: usesVoice,
                microphoneID: AudioDeviceManager.shared.selectedDeviceUID
            )
            try await session.start(filter: filter, options: options, outputURL: ScreenRecordingStore.newRecordingURL())
            activeSession = session
            phase = .recording(since: Date())
        } catch {
            onVoiceCaptureChange?(false)
            fail("Couldn't start recording — \(error.localizedDescription)")
        }
    }

    private func finish() {
        activeSession = nil
        onVoiceCaptureChange?(false)
        reload()
        phase = .idle
    }

    private func fail(_ message: String) {
        lastError = message
        phase = .idle
    }
}
