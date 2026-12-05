import AppKit
import QuartzCore
import SwiftUI
import os

private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "NotchActivityBar", category: "Panel")

@MainActor
final class NotchPanelController {
    let clipboardMonitor = ClipboardMonitor()
    let screenshotMonitor = ScreenshotMonitor()
    let privacyGuardController = PrivacyGuardController()
    let notesController = NotesController()
    let imageCompressorController = ImageCompressorController()
    lazy var meetingRecorderController = MeetingRecorderController()
    let claudeSessionsController = ClaudeSessionsController()
    let screenRecordingController = ScreenRecordingController()

    private let panel: NotchPanel
    private let viewState = NotchViewState()
    private let settingsWindow = SettingsWindowController()
    private let onCheckForUpdates: () -> Void
    private var collapseTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?
    private var idleSleepTask: Task<Void, Never>?
    private var lastPointerActivity = Date.distantPast
    private nonisolated(unsafe) var globalMouseMonitor: Any?
    private nonisolated(unsafe) var localMouseMonitor: Any?
    private nonisolated(unsafe) var screenParametersObserver: Any?
    private var isClickThroughDisabled = false
    private var isHoveringExpandRegion = false

    private(set) var isEnabled = false

    private var reduceMotionEnabled: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    init(onCheckForUpdates: @escaping () -> Void) {
        self.onCheckForUpdates = onCheckForUpdates
        panel = NotchPanel(
            contentRect: NSRect(x: 0, y: 0, width: Theme.expandedOuterWidth, height: Theme.expandedMaxHeight),
            hasShadow: false
        )

        let rootView = NotchRootView(
            state: viewState,
            clipboardMonitor: clipboardMonitor,
            screenshotMonitor: screenshotMonitor,
            privacyGuardController: privacyGuardController,
            meetingRecorderController: meetingRecorderController,
            notesController: notesController,
            imageCompressorController: imageCompressorController,
            claudeSessionsController: claudeSessionsController,
            screenRecordingController: screenRecordingController,
            onRecordScreen: { [weak self] target in
                self?.dismissExpandedPanel()
                self?.screenRecordingController.record(target)
            },
            onCheckForUpdates: { [weak self] in self?.checkForUpdates() },
            onOpenSettings: { [weak self] in self?.openSettings() },
            onStopRecording: { [weak self] in self?.meetingRecorderController.toggleManually() },
            onSelectLanguage: { [weak self] code in
                guard let self else { return }
                self.meetingRecorderController.changeLanguage(to: code)
                self.updateRecordingLanguage()
            }
        )
        panel.contentView = NSHostingView(rootView: rootView)
        viewState.onNotchLayoutChange = { [weak self] in self?.positionPanel() }
        viewState.onAppearanceChange = { [weak self] in self?.applyAppearance() }
        applyAppearance()

        positionPanel()

        clipboardMonitor.onNewItem = { [weak self] _ in self?.showToast(.clipboardCopied) }
        screenshotMonitor.onNewItem = { [weak self] _ in self?.showToast(.screenshotSaved) }
        meetingRecorderController.onRecordingStateChange = { [weak self] recording in
            guard let self else { return }
            self.resetIdleSleepTimer()
            self.viewState.isRecording = recording
            self.updateRecordingLanguage()
            self.viewState.liveTranscript = self.meetingRecorderController.activeTranscriber?.transcript ?? ""
        }
        screenRecordingController.onPhaseChange = { [weak self] in
            guard let self else { return }
            self.resetIdleSleepTimer()
            self.viewState.screenRecordingStartedAt = self.screenRecordingController.recordingStartedAt
        }
        screenRecordingController.onVoiceCaptureChange = { [weak self] active in
            self?.meetingRecorderController.isAutoStartSuppressed = active
        }
        meetingRecorderController.onLiveTranscriptChange = { [weak self] in
            guard let self, self.viewState.isRecording else { return }
            self.viewState.liveTranscript = self.meetingRecorderController.activeTranscriber?.transcript ?? ""
        }
    }

    private func applyAppearance() {
        panel.appearance = viewState.appearance.nsAppearance
        settingsWindow.appearance = viewState.appearance.nsAppearance
    }

    func openSettings() {
        dismissExpandedPanel()
        settingsWindow.show { onClose in
            SettingsView(
                aiSettings: meetingRecorderController.aiSettings,
                apiKeyStore: meetingRecorderController.apiKeyStore,
                permissions: meetingRecorderController.permissions,
                compressionSettings: imageCompressorController.settings,
                notchState: viewState,
                onCheckForUpdates: { [weak self] in self?.checkForUpdates() },
                onClose: onClose
            )
        }
    }

    private func checkForUpdates() {
        // The notch panel sits at `.statusBar` level (always on top), so
        // Sparkle's update window would otherwise render behind it.
        dismissExpandedPanel()
        NSApp.activate(ignoringOtherApps: true)
        onCheckForUpdates()
    }

    private func updateRecordingLanguage() {
        let recorder = meetingRecorderController
        viewState.recordingLanguage = recorder.isRecording
            ? RecordingLanguage(
                languages: recorder.languageOptions,
                selectedCode: recorder.selectedLanguageCode,
                engineSupportsSelection: MeetingLanguageCatalog.isSupported(
                    recorder.selectedLanguageCode,
                    by: recorder.aiSettings.engine
                )
            )
            : nil
    }

    func start() {
        screenParametersObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.positionPanel() }
        }

        setEnabled(true)
        startMouseMonitor()
        resetIdleSleepTimer()
    }

    deinit {
        if let globalMouseMonitor { NSEvent.removeMonitor(globalMouseMonitor) }
        if let localMouseMonitor { NSEvent.removeMonitor(localMouseMonitor) }
        if let screenParametersObserver { NotificationCenter.default.removeObserver(screenParametersObserver) }
    }

    func setEnabled(_ enabled: Bool) {
        guard enabled != isEnabled else { return }
        isEnabled = enabled

        if enabled {
            clipboardMonitor.start()
            screenshotMonitor.start()
            meetingRecorderController.start()
            positionPanel()
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = reduceMotionEnabled ? 0 : 0.22
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().alphaValue = 1
            }
        } else {
            collapseTask?.cancel()
            toastTask?.cancel()
            idleSleepTask?.cancel()
            viewState.toast = nil
            viewState.isExpanded = false
            panel.hasShadow = false
            isHoveringExpandRegion = false
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = reduceMotionEnabled ? 0 : 0.18
                context.timingFunction = CAMediaTimingFunction(name: .easeIn)
                panel.animator().alphaValue = 0
            }, completionHandler: { [weak self] in
                Task { @MainActor in
                    guard let self else { return }
                    self.panel.orderOut(nil)
                    self.panel.alphaValue = 1
                }
            })
            clipboardMonitor.stop()
            screenshotMonitor.stop()
            meetingRecorderController.stop()
            claudeSessionsController.stop()
            privacyGuardController.setMuted(false)
            setClickThroughDisabled(false)
        }
    }

    // MARK: - Hover & click-through gating

    private func handleHoldRelease() {
        guard isEnabled else { return }
        let location = NSEvent.mouseLocation
        let overExpanded = viewState.isExpanded && expandedVisibleFrame.contains(location)
        let overIdlePill = idlePillFrame.contains(location)
        guard !(overExpanded || overIdlePill) else { return }
        isHoveringExpandRegion = false
        scheduleCollapse()
    }

    private func startMouseMonitor() {
        NotchPanelHold.onRelease = { [weak self] in
            Task { @MainActor in self?.handleHoldRelease() }
        }

        NotchPanelHold.onDragMoved = { [weak self] in self?.updateHoverState(isDragging: false) }

        let handler: (NSEvent) -> Void = { [weak self] event in
            guard let self else { return }
            let isDragging = event.type == .leftMouseDragged
            Task { @MainActor in self.updateHoverState(isDragging: isDragging) }
        }
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged], handler: handler)
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { event in
            handler(event)
            return event
        }
    }

    private func updateHoverState(isDragging: Bool = false) {
        guard isEnabled, panel.isVisible else { return }

        // A moving pointer keeps the eyes awake to watch it. Throttled, since
        // restarting the sleep timer on every mouse event is wasted work.
        if viewState.isAsleep || Date.now.timeIntervalSince(lastPointerActivity) > 5 {
            lastPointerActivity = .now
            resetIdleSleepTimer()
        }

        let location = NSEvent.mouseLocation
        let overIdlePill = idlePillFrame.contains(location)
        let overAccessory = !viewState.isExpanded && accessoryFrames.contains { $0.contains(location) }
        let overExpanded = viewState.isExpanded && expandedVisibleFrame.contains(location)

        if overIdlePill || overExpanded {
            resetIdleSleepTimer()
        }
        viewState.isHoveringIdle = overIdlePill && !viewState.isExpanded

        setClickThroughDisabled(overIdlePill || overAccessory || overExpanded)

        if (isDragging || NSEvent.pressedMouseButtons & 1 != 0),
           overIdlePill,
           isDraggingFiles() {
            viewState.selectedTab = .compress
        }

        // Only the idle pill itself (not the extended toast/recording banner
        // beneath it) should trigger expansion — otherwise the expanded panel
        // would cover the banner's Stop button and swallow its clicks.
        let shouldExpand = overIdlePill || overExpanded
        guard shouldExpand != isHoveringExpandRegion else { return }
        isHoveringExpandRegion = shouldExpand

        if shouldExpand {
            collapseTask?.cancel()
            guard !viewState.isExpanded else { return }
            presentExpandedPanel()
        } else {
            scheduleCollapse()
        }
    }

    private func isDraggingFiles() -> Bool {
        let dragPasteboard = NSPasteboard(name: .drag)
        return dragPasteboard.types?.contains(.fileURL) ?? false
    }

    private func presentExpandedPanel() {
        panel.hasShadow = true
        viewState.isExpanded = true
        log.info("Expanded panel opened.")
    }

    private var idlePillFrame: NSRect {
        let frame = panel.frame
        let width = viewState.idleGeometry.width
        let height = viewState.idleGeometry.height
        return NSRect(
            x: frame.midX - width / 2,
            y: frame.maxY - height,
            width: width,
            height: height
        )
    }

    /// Clickable areas under the eyes. They take clicks without opening the
    /// panel, which would swallow the button being aimed at.
    private var accessoryFrames: [NSRect] {
        let frame = panel.frame
        func centered(width: CGFloat, top: CGFloat, height: CGFloat) -> NSRect {
            NSRect(x: frame.midX - width / 2, y: frame.maxY - top - height, width: width, height: height)
        }

        var frames: [NSRect] = []
        if viewState.recordingStripHeight > 0 {
            frames.append(centered(
                width: viewState.closedWidth,
                top: viewState.idleGeometry.height,
                height: viewState.recordingStripHeight
            ))
        }

        let pillTop = viewState.closedHeight + Theme.toastGap
        if viewState.toast != nil {
            frames.append(centered(width: viewState.idleGeometry.width, top: pillTop, height: Theme.toastPillHeight))
        } else if claudeSessionsController.ownedAgents.contains(where: { $0.pendingPermission != nil }) {
            frames.append(centered(width: Theme.recordingPillWidth, top: pillTop, height: Theme.accessoryPillHeight))
        }
        return frames
    }

    private var expandedVisibleFrame: NSRect {
        let frame = panel.frame
        let height = min(max(viewState.expandedContentHeight, viewState.idleGeometry.height), viewState.expandedMaxHeight)
        return NSRect(
            x: frame.midX - Theme.expandedOuterWidth / 2,
            y: frame.maxY - height,
            width: Theme.expandedOuterWidth,
            height: height
        )
    }

    private func setClickThroughDisabled(_ disabled: Bool) {
        guard disabled != isClickThroughDisabled else { return }
        isClickThroughDisabled = disabled
        panel.ignoresMouseEvents = !disabled
    }

    private var mainScreen: NSScreen? {
        NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main ?? NSScreen.screens.first
    }

    private func positionPanel() {
        guard isEnabled, let screen = mainScreen else { return }
        let geometry = NotchGeometry.resolve(
            for: screen,
            size: viewState.notchSize,
            showsCompanion: viewState.showCompanion
        )
        viewState.idleGeometry = geometry
        viewState.idleCornerRadius = geometry.hasPhysicalNotch
            ? 14 * viewState.notchSize.scale
            : min(10 * viewState.notchSize.scale, geometry.height / 2)

        let frame = NSRect(
            x: screen.frame.midX - Theme.expandedOuterWidth / 2,
            y: screen.frame.maxY - viewState.expandedMaxHeight,
            width: Theme.expandedOuterWidth,
            height: viewState.expandedMaxHeight
        )
        panel.setFrame(frame, display: true)
        viewState.eyeAnchor = CGPoint(
            x: screen.frame.midX,
            y: screen.frame.maxY - (geometry.height + geometry.cameraInset) / 2
        )
    }

    private func showToast(_ toast: NotchToast) {
        guard isEnabled, !viewState.isExpanded else { return }

        resetIdleSleepTimer()
        toastTask?.cancel()
        viewState.toast = toast

        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Theme.toastDuration))
            guard !Task.isCancelled, let self else { return }
            self.viewState.toast = nil
        }
    }

    private func resetIdleSleepTimer() {
        viewState.isAsleep = false
        idleSleepTask?.cancel()
        idleSleepTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(120))
            guard !Task.isCancelled, let self else { return }
            if !self.viewState.isExpanded && !self.viewState.isRecording {
                self.viewState.isAsleep = true
            }
        }
    }

    private func scheduleCollapse() {
        // A modal picker (folder chooser) has the cursor; folding up now would
        // take the form that opened it down with the panel.
        guard !NotchPanelHold.isHeld else { return }
        collapseTask?.cancel()
        collapseTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(220))
            guard !Task.isCancelled else { return }
            self?.dismissExpandedPanel()
        }
    }

    private func dismissExpandedPanel() {
        guard viewState.isExpanded else { return }
        log.info("Expanded panel closed.")
        viewState.isExpanded = false
        panel.hasShadow = false
    }
}
