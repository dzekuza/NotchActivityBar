import AppKit
import CoreAudio
import Foundation
import Observation
import os

private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "NotchActivityBar", category: "CallDetect")

/// Best-effort signal that a call/meeting is likely active: some *other*
/// process (WhatsApp, a browser tab running Meet, Zoom, etc.) has an active
/// mic tap.
///
/// The "other" is the whole point. The obvious signal —
/// `kAudioDevicePropertyDeviceIsRunningSomewhere` on the default input device —
/// cannot say *who* is using the mic, and once we start recording we are
/// ourselves holding that device open via `MeetingAudioCapture`. Watching it
/// meant the falling edge never arrived and a recording never stopped itself.
/// So the primary check walks CoreAudio's per-process object list and skips our
/// own PID.
///
/// Holding the mic open is not on its own a call, though — dictation, Voice
/// Memos, a meeting app idling on its device-test screen and a menu-bar
/// recorder all do it, and treating any of them as a meeting is what made the
/// app look like it recorded "whenever it heard noise". So a capturing process
/// only counts as a call when it is *also* playing audio back (a call has two
/// ends; a recorder has one), or when it is one of the known call apps that
/// may legitimately have its output silent.
@MainActor
@Observable
final class CallActivityDetector {
    private(set) var isCallLikelyActive = false

    /// Name of the app whose capture started the current detection, for logs
    /// and for naming what the panel is recording.
    private(set) var activeCallAppName: String?

    /// Apps whose mic use is always a call, even with no audio coming back —
    /// a participant who joined muted, or a call the user has silenced. Every
    /// other app (browsers included) has to prove it with two-way audio.
    private static let knownCallAppBundleIDs: Set<String> = [
        "net.whatsapp.WhatsApp",
        "com.whatsapp.WhatsApp",
        "desktop.WhatsApp",
        "us.zoom.xos",
        "com.microsoft.teams",
        "com.microsoft.teams2",
        "com.apple.FaceTime",
        "com.tinyspeck.slackmacgap",
        "com.hnc.Discord",
        "ru.keepcoder.Telegram",
        "org.telegram.desktop",
        "com.skype.skype",
        "com.webex.meetingmanager",
        "Cisco-Systems.Spark",
        "com.google.Chrome.app.kjgfgldnnfoeklkmfkjfagphfepbbdan",
    ]

    /// False when CoreAudio wouldn't give us the per-process list and we fell
    /// back to the device-level property. In that mode the signal includes our
    /// own capture, so it can start a recording but never end one.
    private(set) var usesProcessLevelDetection = true

    var onChange: ((Bool) -> Void)?

    private var timer: Timer?
    private let pollInterval: TimeInterval = 2.0

    /// A call going quiet for one poll is usually not a call ending — clients
    /// release and re-acquire the mic tap on a device switch, on mute, or when
    /// renegotiating a stream. Require a few consecutive quiet polls (~6s)
    /// before believing it. The rising edge is not debounced: starting late
    /// loses the opening of the meeting.
    private let inactivePollsBeforeStop = 3
    private var consecutiveInactivePolls = 0

    func start() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: pollInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.poll() }
        }
        poll()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func poll() {
        let active = sampleMicrophoneActivity()

        if active {
            consecutiveInactivePolls = 0
            guard !isCallLikelyActive else { return }
            isCallLikelyActive = true
            onChange?(true)
            return
        }

        guard isCallLikelyActive else { return }
        consecutiveInactivePolls += 1
        guard consecutiveInactivePolls >= inactivePollsBeforeStop else { return }
        consecutiveInactivePolls = 0
        isCallLikelyActive = false
        onChange?(false)
    }

    private func sampleMicrophoneActivity() -> Bool {
        if let call = Self.otherProcessOnACall() {
            usesProcessLevelDetection = true
            if call.active, activeCallAppName != call.appName {
                activeCallAppName = call.appName
                log.notice("Call-like capture detected in \(call.appName ?? "an unidentified app", privacy: .public)")
            } else if !call.active {
                activeCallAppName = nil
            }
            return call.active
        }
        usesProcessLevelDetection = false
        activeCallAppName = nil
        return Self.isDefaultInputRunningSomewhere()
    }

    /// Whether any process *other than us* is on something that looks like a
    /// call, or nil if CoreAudio wouldn't answer (in which case the caller
    /// falls back to the device-level signal).
    @MainActor
    private static func otherProcessOnACall() -> (active: Bool, appName: String?)? {
        var listAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyProcessObjectList,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let systemObject = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectHasProperty(systemObject, &listAddress) else { return nil }

        var dataSize: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(systemObject, &listAddress, 0, nil, &dataSize) == noErr,
              dataSize >= UInt32(MemoryLayout<AudioObjectID>.size)
        else { return nil }

        let count = Int(dataSize) / MemoryLayout<AudioObjectID>.size
        var processObjects = [AudioObjectID](repeating: 0, count: count)
        let status = processObjects.withUnsafeMutableBytes { buffer -> OSStatus in
            var size = dataSize
            return AudioObjectGetPropertyData(systemObject, &listAddress, 0, nil, &size, buffer.baseAddress!)
        }
        guard status == noErr else { return nil }

        let ownPID = ProcessInfo.processInfo.processIdentifier
        for processObject in processObjects {
            // A process can disappear between the list snapshot and these
            // reads; a failed read just means "not this one".
            guard let pid = pid(of: processObject), pid != ownPID else { continue }
            guard isRunningInput(processObject) else { continue }

            let app = NSRunningApplication(processIdentifier: pid)
            let bundleID = app?.bundleIdentifier
            let isTwoWayAudio = isRunningOutput(processObject)
            let isKnownCallApp = bundleID.map(knownCallAppBundleIDs.contains) ?? false
            guard isTwoWayAudio || isKnownCallApp else {
                log.debug("Ignoring one-way mic use by \(bundleID ?? "pid \(pid)", privacy: .public)")
                continue
            }
            return (true, app?.localizedName ?? bundleID)
        }
        return (false, nil)
    }

    private static func pid(of processObject: AudioObjectID) -> pid_t? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioProcessPropertyPID,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectHasProperty(processObject, &address) else { return nil }

        var pid: pid_t = 0
        var size = UInt32(MemoryLayout<pid_t>.size)
        guard AudioObjectGetPropertyData(processObject, &address, 0, nil, &size, &pid) == noErr else { return nil }
        return pid
    }

    private static func isRunningInput(_ processObject: AudioObjectID) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioProcessPropertyIsRunningInput,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectHasProperty(processObject, &address) else { return false }

        var isRunning: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(processObject, &address, 0, nil, &size, &isRunning) == noErr else { return false }
        return isRunning != 0
    }

    /// Playback is what separates a call from a recorder: the other end's
    /// audio has to come out somewhere.
    private static func isRunningOutput(_ processObject: AudioObjectID) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioProcessPropertyIsRunningOutput,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectHasProperty(processObject, &address) else { return false }

        var isRunning: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(processObject, &address, 0, nil, &size, &isRunning) == noErr else { return false }
        return isRunning != 0
    }

    /// Fallback for when the per-process list is unavailable. Cannot tell our
    /// own capture apart from anyone else's.
    private static func isDefaultInputRunningSomewhere() -> Bool {
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var deviceAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &deviceAddress, 0, nil, &size, &deviceID) == noErr,
              deviceID != 0
        else { return false }

        var runningAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectHasProperty(deviceID, &runningAddress) else { return false }

        var isRunning: UInt32 = 0
        var runningSize = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(deviceID, &runningAddress, 0, nil, &runningSize, &isRunning) == noErr else { return false }
        return isRunning != 0
    }
}
