import AppKit
import SwiftUI

@Observable
@MainActor
final class NotchViewState {
    private static let companionEnabledKey = "notchCompanion.enabled"

    private static let notchSizeKey = "notch.size"

    var isExpanded = false
    var isHoveringIdle = false
    var isAsleep = false
    var showCompanion: Bool {
        didSet { UserDefaults.standard.set(showCompanion, forKey: Self.companionEnabledKey) }
    }
    var notchSize: NotchSize {
        didSet {
            UserDefaults.standard.set(notchSize.rawValue, forKey: Self.notchSizeKey)
            onNotchSizeChange?()
        }
    }
    @ObservationIgnored var onNotchSizeChange: (() -> Void)?
    var idleGeometry = NotchGeometry(width: Theme.idleWidth, height: Theme.idleHeight, hasPhysicalNotch: false)
    var idleCornerRadius: CGFloat = 14
    /// Grows by the camera strip so the padding below it doesn't eat into the
    /// height budget of the tabs.
    var expandedMaxHeight: CGFloat { Theme.expandedMaxHeight + idleGeometry.cameraInset }
    var toast: NotchToast?
    var isRecording = false
    var liveTranscript = ""
    var languagePrompt: LanguagePrompt?
    var selectedTab: AppTab = .clipboard
    var expandedContentHeight: CGFloat = Theme.expandedMaxHeight

    init() {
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
    let onCheckForUpdates: () -> Void
    let onStopRecording: () -> Void
    let onSelectLanguage: (String) -> Void
    let onConfirmLanguage: () -> Void

    @State private var launchAtLogin = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var pendingAgent: ClaudeOwnedAgent? {
        claudeSessionsController.ownedAgents.first { $0.pendingPermission != nil }
    }

    private var notchyMood: NotchyMood {
        if state.isRecording { return .recording }
        if pendingAgent != nil { return .agentWaiting }
        if state.isHoveringIdle { return .hoverLooking }
        if state.isAsleep { return .asleep }
        return .walking
    }

    private var statusDotColor: Color {
        if state.isRecording { return Theme.danger }
        if pendingAgent != nil { return Color(red: 0.353, green: 0.635, blue: 1.0) }
        if state.toast != nil { return Color(red: 0.298, green: 0.765, blue: 0.541) }
        return state.showCompanion ? Color(red: 0.467, green: 0.467, blue: 0.490) : Theme.amber
    }

    private var activeWidth: CGFloat {
        state.isExpanded ? Theme.expandedWidth : state.idleGeometry.width
    }

    private var activeHeight: CGFloat {
        if state.isExpanded {
            return min(max(state.expandedContentHeight, state.idleGeometry.height), state.expandedMaxHeight)
        }
        return state.idleGeometry.height
    }

    private var activeBottomRadius: CGFloat {
        state.isExpanded ? Theme.panelCornerRadius : state.idleCornerRadius
    }

    private var notchShape: NotchShape {
        NotchShape(topCornerRadius: Theme.notchTopCornerRadius, bottomCornerRadius: activeBottomRadius)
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
                        notchState: state,
                        onCheckForUpdates: onCheckForUpdates,
                        selectedTab: $state.selectedTab,
                        onHeightChange: { height in
                            state.expandedContentHeight = height
                        }
                    )
                    .transition(.opacity)
                } else {
                    idleNotchContent
                        .frame(width: idleContentWidth, height: state.idleGeometry.height / idleContentScale)
                        .scaleEffect(idleContentScale)
                        .frame(width: state.idleGeometry.width, height: state.idleGeometry.height)
                        .transition(.opacity)
                }
            }
            .frame(width: activeWidth, height: activeHeight, alignment: .top)
            .background {
                if !reduceTransparency {
                    AppleGlassBackground(shape: notchShape)
                } else {
                    notchShape.fill(Theme.panelBackground)
                }
            }
            .overlay {
                notchShape.stroke(
                    LinearGradient(
                        colors: [
                            Theme.panelGlassHighlightTop,
                            Theme.panelGlassHighlightBottom,
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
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
                    pillHeight: state.idleGeometry.height,
                    toast: state.toast,
                    isRecording: state.isRecording,
                    liveTranscript: state.liveTranscript,
                    onStopRecording: onStopRecording,
                    languagePrompt: state.languagePrompt,
                    onSelectLanguage: onSelectLanguage,
                    onConfirmLanguage: onConfirmLanguage,
                    pendingAgent: pendingAgent,
                    onRespondAgentPermission: { agent, allow in
                        claudeSessionsController.respondToPermission(agent, allow: allow)
                    }
                )
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
        }
        .frame(width: Theme.expandedWidth, height: state.expandedMaxHeight, alignment: .top)
        .animation(Theme.Motion.springDefault(reduceMotion: reduceMotion), value: state.isExpanded)
        .animation(Theme.Motion.springDefault(reduceMotion: reduceMotion), value: state.expandedContentHeight)
        .animation(Theme.Motion.springDefault(reduceMotion: reduceMotion), value: state.toast)
        .animation(Theme.Motion.springDefault(reduceMotion: reduceMotion), value: state.isRecording)
        .animation(Theme.Motion.springDefault(reduceMotion: reduceMotion), value: state.languagePrompt)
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

    /// Grows the pill's contents with the chosen size, but never past what fits
    /// the pill's height (a menu bar is shorter than the companion).
    private var idleContentScale: CGFloat {
        min(state.notchSize.scale, state.idleGeometry.height / Theme.companionHeight)
    }

    private var idleContentWidth: CGFloat {
        state.idleGeometry.width / idleContentScale
    }

    @ViewBuilder
    private var idleNotchContent: some View {
        if state.showCompanion {
            HStack(spacing: 0) {
                NotchyCompanionView(
                    mood: notchyMood,
                    trackWidth: max(idleContentWidth - 42, 40)
                )
                .padding(.leading, 14)

                Spacer(minLength: 4)

                Circle()
                    .fill(statusDotColor)
                    .frame(width: 7, height: 7)
                    .shadow(color: statusDotColor.opacity(0.6), radius: 3)
                    .padding(.trailing, 14)
            }
        } else {
            Circle()
                .fill(statusDotColor)
                .frame(width: 6, height: 6)
                .shadow(color: statusDotColor.opacity(0.6), radius: 4)
                .opacity(state.toast == nil && !state.isRecording ? 1 : 0)
        }
    }
}

/// True behind-window Apple Liquid Glass backing using `NSVisualEffectView`
/// with `.active` state (required for `.nonactivatingPanel` windows) and a
/// light specular tint.
private struct AppleGlassBackground<S: Shape>: View {
    let shape: S

    var body: some View {
        VisualEffectGlassView()
            .overlay(Theme.panelTranslucentTint)
            .clipShape(shape)
    }
}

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
