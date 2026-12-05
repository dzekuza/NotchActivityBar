import AppKit
import SwiftUI

@Observable
@MainActor
final class NotchViewState {
    private static let companionEnabledKey = "notchCompanion.enabled"

    private static let notchSizeKey = "notch.size"
    private static let appearanceKey = "notch.appearance"

    var isExpanded = false
    var isHoveringIdle = false
    var isAsleep = false
    var showCompanion: Bool {
        didSet {
            UserDefaults.standard.set(showCompanion, forKey: Self.companionEnabledKey)
            onNotchLayoutChange?()
        }
    }
    var notchSize: NotchSize {
        didSet {
            UserDefaults.standard.set(notchSize.rawValue, forKey: Self.notchSizeKey)
            onNotchLayoutChange?()
        }
    }
    @ObservationIgnored var onNotchLayoutChange: (() -> Void)?
    var appearance: PanelAppearance {
        didSet {
            UserDefaults.standard.set(appearance.rawValue, forKey: Self.appearanceKey)
            onAppearanceChange?()
        }
    }
    @ObservationIgnored var onAppearanceChange: (() -> Void)?
    var idleGeometry = NotchGeometry(width: Theme.idleWidth, height: Theme.idleHeight, hasPhysicalNotch: false)
    var idleCornerRadius: CGFloat = 14
    /// Screen position of the closed notch's eyes, which the gaze is measured from.
    var eyeAnchor: CGPoint = .zero
    /// Grows by the camera strip so the padding below it doesn't eat into the
    /// height budget of the tabs.
    var expandedMaxHeight: CGFloat { Theme.expandedMaxHeight + idleGeometry.cameraInset }
    var toast: NotchToast?
    var isRecording = false
    var liveTranscript = ""
    var screenRecordingStartedAt: Date?

    /// The closed notch grows a row under the eyes for each running recording.
    var recordingStripHeight: CGFloat {
        let rows = (isRecording ? 1 : 0) + (screenRecordingStartedAt == nil ? 0 : 1)
        return CGFloat(rows) * Theme.recordingStripHeight
    }
    var closedWidth: CGFloat {
        recordingStripHeight > 0 ? max(idleGeometry.width, Theme.recordingPillWidth) : idleGeometry.width
    }
    var closedHeight: CGFloat { idleGeometry.height + recordingStripHeight }
    var recordingLanguage: RecordingLanguage?
    var selectedTab: AppTab = .clipboard
    var expandedContentHeight: CGFloat = Theme.expandedMaxHeight

    init() {
        appearance = UserDefaults.standard.string(forKey: Self.appearanceKey)
            .flatMap(PanelAppearance.init(rawValue:)) ?? .system
        notchSize = NotchSize(rawValue: UserDefaults.standard.double(forKey: Self.notchSizeKey)) ?? .regular
        if UserDefaults.standard.object(forKey: Self.companionEnabledKey) == nil {
            showCompanion = true
        } else {
            showCompanion = UserDefaults.standard.bool(forKey: Self.companionEnabledKey)
        }
    }
}

/// Single unified SwiftUI root hosted inside the sole `NotchPanel`.
/// Morphs a single `NotchShape` container between the compact idle notch pill
/// (with Notchy companion) and the full expanded panel so open, close, and
/// tab-resize transitions share one coordinate space and remain interruptible.
struct NotchRootView: View {
    @Bindable var state: NotchViewState
    let clipboardMonitor: ClipboardMonitor
    let screenshotMonitor: ScreenshotMonitor
    let privacyGuardController: PrivacyGuardController
    let meetingRecorderController: MeetingRecorderController
    let notesController: NotesController
    let imageCompressorController: ImageCompressorController
    let claudeSessionsController: ClaudeSessionsController
    let screenRecordingController: ScreenRecordingController
    let onRecordScreen: (ScreenRecordingTarget) -> Void
    let onCheckForUpdates: () -> Void
    let onOpenSettings: () -> Void
    let onStopRecording: () -> Void
    let onSelectLanguage: (String) -> Void

    @State private var launchAtLogin = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var pendingAgent: ClaudeOwnedAgent? {
        claudeSessionsController.ownedAgents.first { $0.pendingPermission != nil }
    }

    private var notchyMood: NotchyMood {
        if state.isRecording || state.screenRecordingStartedAt != nil { return .recording }
        if pendingAgent != nil { return .agentWaiting }
        if state.isHoveringIdle { return .hoverLooking }
        if state.isAsleep { return .asleep }
        return .idle
    }

    private var statusDotColor: Color {
        if state.isRecording { return Theme.danger }
        if pendingAgent != nil { return Theme.info }
        if state.toast != nil { return Theme.success }
        return Theme.amber
    }

    private var activeWidth: CGFloat {
        state.isExpanded ? Theme.expandedOuterWidth : state.closedWidth
    }

    private var activeHeight: CGFloat {
        if state.isExpanded {
            return min(max(state.expandedContentHeight, state.idleGeometry.height), state.expandedMaxHeight)
        }
        return state.closedHeight
    }

    private var activeBottomRadius: CGFloat {
        state.isExpanded ? Theme.panelCornerRadius : state.idleCornerRadius
    }

    private var notchShape: NotchShape {
        NotchShape(
            topCornerRadius: state.isExpanded ? Theme.expandedTopCornerRadius : Theme.notchTopCornerRadius,
            bottomCornerRadius: activeBottomRadius
        )
    }

    var body: some View {
        ZStack(alignment: .top) {
            ZStack(alignment: .top) {
                if state.isExpanded {
                    ExpandedPanelView(
                        clipboardMonitor: clipboardMonitor,
                        screenshotMonitor: screenshotMonitor,
                        privacyGuardController: privacyGuardController,
                        meetingRecorderController: meetingRecorderController,
                        notesController: notesController,
                        imageCompressorController: imageCompressorController,
                        claudeSessionsController: claudeSessionsController,
                        screenRecordingController: screenRecordingController,
                        onRecordScreen: onRecordScreen,
                        notchState: state,
                        onCheckForUpdates: onCheckForUpdates,
                        onOpenSettings: onOpenSettings,
                        selectedTab: $state.selectedTab,
                        onHeightChange: { height in
                            state.expandedContentHeight = height
                        }
                    )
                    .transition(.opacity)
                } else {
                    VStack(spacing: 0) {
                        idleNotchContent
                            .frame(width: state.idleGeometry.width, height: state.idleGeometry.height)
                        if let startedAt = state.screenRecordingStartedAt {
                            ScreenRecordingStripView(startedAt: startedAt, onStop: screenRecordingController.stop)
                                .frame(width: state.closedWidth)
                                .transition(.opacity)
                        }
                        if state.isRecording {
                            RecordingStripView(
                                transcript: state.liveTranscript,
                                language: state.recordingLanguage,
                                onSelectLanguage: onSelectLanguage,
                                onStop: onStopRecording
                            )
                                .frame(width: state.closedWidth)
                                .transition(.opacity)
                        }
                    }
                    .transition(.opacity)
                }
            }
            .frame(width: activeWidth, height: activeHeight, alignment: .top)
            // Layered above the glass and faded, so opening doesn't rebuild the content.
            .background { notchShape.fill(Theme.idleNotchBackground).opacity(state.isExpanded ? 0 : 1) }
            .glassSurface(
                in: notchShape,
                outline: LinearGradient(
                    colors: [Theme.panelGlassHighlightTop, Theme.panelGlassHighlightBottom],
                    startPoint: .top,
                    endPoint: .bottom
                )
            ) {
                // Pre-Liquid Glass imitation: behind-window blur plus a light tint.
                VisualEffectGlassView()
                    .overlay(Theme.panelTranslucentTint)
            }
            .clipShape(notchShape)
            .contentShape(notchShape)
            .contextMenu {
                if !state.isExpanded {
                    Toggle("Show Notchy Companion", isOn: $state.showCompanion)
                    Toggle("Launch at Login", isOn: $launchAtLogin)
                        .onChange(of: launchAtLogin) { _, newValue in
                            let actual = LoginItemManager.setEnabled(newValue)
                            if actual != newValue { launchAtLogin = actual }
                        }
                    Divider()
                    Button("Quit Notch Activity Bar") {
                        NSApp.terminate(nil)
                    }
                }
            }

            if !state.isExpanded {
                IdleAccessoryPillsView(
                    pillHeight: state.closedHeight,
                    toast: state.toast,
                    pendingAgent: pendingAgent,
                    onRespondAgentPermission: { agent, allow in
                        claudeSessionsController.respondToPermission(agent, allow: allow)
                    }
                )
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
        }
        .frame(width: Theme.expandedOuterWidth, height: state.expandedMaxHeight, alignment: .top)
        .animation(Theme.Motion.springDefault(reduceMotion: reduceMotion), value: state.isExpanded)
        .animation(Theme.Motion.springDefault(reduceMotion: reduceMotion), value: state.expandedContentHeight)
        .animation(Theme.Motion.springDefault(reduceMotion: reduceMotion), value: state.toast)
        .animation(Theme.Motion.springDefault(reduceMotion: reduceMotion), value: state.isRecording)
        .animation(Theme.Motion.springDefault(reduceMotion: reduceMotion), value: state.screenRecordingStartedAt)
        .onAppear { launchAtLogin = LoginItemManager.isEnabled }
        .onChange(of: meetingRecorderController.isRecording) { _, isRecording in
            if isRecording {
                state.selectedTab = .meetings
            }
        }
        .onChange(of: state.selectedTab) { _, newValue in
            if newValue == .claudeSessions {
                claudeSessionsController.start()
            }
        }
    }

    private var showsStatusDot: Bool {
        pendingAgent != nil || state.toast != nil
    }

    @ViewBuilder
    private var idleNotchContent: some View {
        if state.showCompanion {
            NotchyCompanionView(mood: notchyMood, anchor: state.eyeAnchor)
                .scaleEffect(state.notchSize.scale)
                .frame(
                    width: state.idleGeometry.width,
                    height: state.idleGeometry.height - state.idleGeometry.cameraInset
                )
                .overlay(alignment: .trailing) {
                    if showsStatusDot {
                        statusDot.padding(.trailing, 14)
                    }
                }
                .padding(.top, state.idleGeometry.cameraInset)
        } else {
            statusDot
                .opacity(state.toast == nil && state.recordingStripHeight == 0 ? 1 : 0)
        }
    }

    private var statusDot: some View {
        Circle()
            .fill(statusDotColor)
            .frame(width: 7, height: 7)
            .shadow(color: statusDotColor.opacity(0.6), radius: 3)
    }
}

/// Behind-window blur with `.active` state, required for `.nonactivatingPanel`
/// windows. Only used before macOS 26.
private struct VisualEffectGlassView: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
