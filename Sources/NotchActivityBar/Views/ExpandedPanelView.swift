import AppKit
import SwiftUI

struct ExpandedPanelView: View {
    let clipboardMonitor: ClipboardMonitor
    let screenshotMonitor: ScreenshotMonitor
    let privacyGuardController: PrivacyGuardController
    let meetingRecorderController: MeetingRecorderController
    let notesController: NotesController
    let claudeSessionsController: ClaudeSessionsController
    let onCheckForUpdates: () -> Void
    @Binding var selectedTab: AppTab
    var onHeightChange: (CGFloat) -> Void = { _ in }

    @State private var searchText = ""
    @State private var expandedScreenshotExtraction: ScreenshotItem?
    @State private var contentOpacity: Double = 1

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SearchBarView(
                text: $searchText,
                onClearAll: clearActiveTab,
                isPrivacyMuted: privacyGuardController.isMuted,
                cameraAccessDenied: privacyGuardController.cameraAccessDenied,
                isRecording: meetingRecorderController.isRecording,
                onToggleRecording: { meetingRecorderController.toggleManually() },
                onTogglePrivacyMute: privacyGuardController.toggle
            )
            persistentLiveBanner
            TabPillBarView(selection: $selectedTab, counts: [
                .clipboard: clipboardMonitor.items.count,
                .screenshots: screenshotMonitor.items.count,
                .meetings: meetingRecorderController.pastSessions.count,
                .notes: notesController.notes.count,
                .claudeSessions: claudeSessionsController.ownedAgents.count,
            ])
            content
                .frame(width: Theme.expandedWidth)
                // The tab swap itself stays atomic (see `TabPillBarView`) so
                // the measured height never passes through the union of two
                // tabs. That leaves the new tab popping in fully formed while
                // the window is still animating to its height — most visible
                // on Meetings and Notes, the two tabs tall enough to actually
                // resize the panel. Fading the incoming tab in covers that:
                // opacity is the one thing that can animate here without
                // feeding `onHeightChange`.
                .opacity(contentOpacity)
                .onChange(of: selectedTab) {
                    guard !reduceMotion else { return }
                    contentOpacity = 0
                    // Hopping to the next runloop pass matters: mutating the
                    // state twice inside one update coalesces into a single
                    // value and nothing animates at all.
                    Task { @MainActor in
                        withAnimation(.easeOut(duration: 0.22)) { contentOpacity = 1 }
                    }
                }
        }
        .frame(width: Theme.expandedWidth)
        // Measure the stack's *natural* height here, before it is stretched to
        // fill the window below — that ideal height is what the panel frame is
        // sized from.
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onChange(of: proxy.size.height, initial: true) { _, newValue in
                        onHeightChange(newValue)
                    }
            }
        }
        // Pin the content to the top and let it fill the window, then paint the
        // panel shape on *that* frame rather than on the content's own height.
        //
        // Painting the background on the content instead (the previous order)
        // made the visible panel exactly as tall as the SwiftUI content while
        // the window animated to the new height on AppKit's separate clock. For
        // the ~0.18s the two disagreed, the rounded shape was a different size
        // than the window it sat in, which is what read as the panel jumping at
        // its top and bottom edges on every tab switch. Anchored to the window
        // frame, the shape now animates as one with it.
        .frame(maxHeight: .infinity, alignment: .top)
        .background(
            Theme.panelBackground,
            in: NotchShape(topCornerRadius: Theme.notchTopCornerRadius, bottomCornerRadius: Theme.panelCornerRadius)
        )
        .clipShape(
            NotchShape(topCornerRadius: Theme.notchTopCornerRadius, bottomCornerRadius: Theme.panelCornerRadius)
        )
        .overlay {
            if let item = expandedScreenshotExtraction {
                ScreenshotExtractionOverlay(
                    item: item,
                    state: screenshotMonitor.extractionStates[item.url],
                    hasAPIKey: meetingRecorderController.apiKeyStore.hasKey,
                    onClose: { expandedScreenshotExtraction = nil },
                    onRetry: { beginExtraction(for: item) }
                )
                .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: expandedScreenshotExtraction)
    }

    @ViewBuilder
    private var persistentLiveBanner: some View {
        if meetingRecorderController.isRecording && selectedTab != .meetings {
            HStack(spacing: 8) {
                Circle()
                    .fill(Theme.danger)
                    .frame(width: 7, height: 7)
                if meetingRecorderController.activeTranscriber?.transcript.isEmpty ?? true {
                    TranscribingIndicatorView()
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Text(meetingRecorderController.activeTranscriber?.transcript ?? "")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.primaryText)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Button("Stop") {
                    meetingRecorderController.toggleManually()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.danger)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(Theme.danger.opacity(0.18)))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: Theme.rowCornerRadius, style: .continuous))
            .padding(.horizontal, 16)
            .padding(.bottom, 6)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch selectedTab {
        case .clipboard:
            ClipboardTabView(monitor: clipboardMonitor, searchText: searchText)
                .transition(.opacity)
        case .screenshots:
            ScreenshotCardScrollView(
                items: filteredScreenshotItems,
                isSearching: !searchText.isEmpty,
                extractionStates: screenshotMonitor.extractionStates,
                onDelete: { item in screenshotMonitor.delete(item) },
                onExtractText: { item in
                    expandedScreenshotExtraction = item
                    beginExtraction(for: item)
                }
            )
            .transition(.opacity)
        case .meetings:
            MeetingsTabView(controller: meetingRecorderController, searchText: searchText)
                .transition(.opacity)
        case .notes:
            NotesTabView(controller: notesController, searchText: searchText)
                .transition(.opacity)
        case .claudeSessions:
            ClaudeSessionsTabView(controller: claudeSessionsController, searchText: searchText)
                .transition(.opacity)
        case .settings:
            SettingsTabView(
                aiSettings: meetingRecorderController.aiSettings,
                apiKeyStore: meetingRecorderController.apiKeyStore,
                permissions: meetingRecorderController.permissions,
                onCheckForUpdates: onCheckForUpdates
            )
                .transition(.opacity)
        }
    }

    private var filteredScreenshotItems: [ScreenshotItem] {
        guard !searchText.isEmpty else { return screenshotMonitor.items }
        return screenshotMonitor.items.filter { $0.appName.localizedCaseInsensitiveContains(searchText) }
    }

    private func beginExtraction(for item: ScreenshotItem) {
        guard let apiKey = meetingRecorderController.apiKeyStore.apiKey, !apiKey.isEmpty else { return }
        if case .success = screenshotMonitor.extractionStates[item.url] { return }
        screenshotMonitor.extractText(for: item, apiKey: apiKey)
    }

    private func clearActiveTab() {
        switch selectedTab {
        case .clipboard:
            clipboardMonitor.clear()
        case .notes:
            notesController.clear()
        case .screenshots, .meetings, .settings, .claudeSessions:
            break
        }
    }
}
