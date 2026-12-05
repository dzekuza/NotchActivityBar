import AppKit
import SwiftUI

enum PanelModal: Equatable {
    case screenshotExtraction(ScreenshotItem)
    case meeting(UUID)
    case note(NoteItem)
}

struct ExpandedPanelView: View {
    let clipboardMonitor: ClipboardMonitor
    let screenshotMonitor: ScreenshotMonitor
    let privacyGuardController: PrivacyGuardController
    let meetingRecorderController: MeetingRecorderController
    let notesController: NotesController
    let imageCompressorController: ImageCompressorController
    let claudeSessionsController: ClaudeSessionsController
    let notchState: NotchViewState
    let onCheckForUpdates: () -> Void
    @Binding var selectedTab: AppTab
    var onHeightChange: (CGFloat) -> Void = { _ in }

    @State private var searchText = ""
    @State private var activeModal: PanelModal?
    @State private var contentOpacity: Double = 1

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SearchBarView(
                text: $searchText,
                activeTab: selectedTab,
                onClearAll: clearActiveTab,
                onCheckForUpdates: onCheckForUpdates,
                isPrivacyMuted: privacyGuardController.isMuted,
                cameraAccessDenied: privacyGuardController.cameraAccessDenied,
                isRecording: meetingRecorderController.isRecording,
                onToggleRecording: { meetingRecorderController.toggleManually() },
                onTogglePrivacyMute: privacyGuardController.toggle
            )
            TabPillBarView(selection: $selectedTab, counts: [
                .clipboard: clipboardMonitor.items.count,
                .screenshots: screenshotMonitor.items.count,
                .meetings: meetingRecorderController.pastSessions.count,
                .notes: notesController.notes.count,
                .compress: imageCompressorController.items.count,
                .claudeSessions: claudeSessionsController.ownedAgents.count,
            ])
            content
                .frame(width: Theme.expandedWidth)
                // The tab swap itself stays atomic (see `TabPillBarView`) so
                // the measured height never passes through the union of two
                // tabs. Opacity is the one thing that can animate here without
                // feeding `onHeightChange`.
                .opacity(contentOpacity)
                .onChange(of: selectedTab) {
                    guard !reduceMotion else { return }
                    contentOpacity = 0
                    Task { @MainActor in
                        withAnimation(Theme.Motion.springSnappy(reduceMotion: reduceMotion)) {
                            contentOpacity = 1
                        }
                    }
                }
            persistentLiveBanner
        }
        .frame(width: Theme.expandedWidth)
        // Keep the top row out from behind the camera housing. Applied before
        // measuring so the panel grows by the same amount.
        .padding(.top, notchState.idleGeometry.cameraInset)
        .padding(.bottom, Theme.expandedBottomPadding)
        // Measure the stack's *natural* height so the enclosing `NotchRootView`
        // can morph its `NotchShape` to match.
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onChange(of: proxy.size.height, initial: true) { _, newValue in
                        onHeightChange(newValue)
                    }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .overlay {
            modalOverlay
                .padding(.top, notchState.idleGeometry.cameraInset)
        }
        .animation(Theme.Motion.springSnappy(reduceMotion: reduceMotion), value: activeModal)
    }

    @ViewBuilder
    private var modalOverlay: some View {
        switch activeModal {
        case .screenshotExtraction(let item):
            ScreenshotExtractionOverlay(
                item: item,
                state: screenshotMonitor.extractionStates[item.url],
                hasAPIKey: meetingRecorderController.apiKeyStore.hasKey,
                onClose: { activeModal = nil },
                onRetry: { beginExtraction(for: item) }
            )
            .transition(modalTransition)

        case .meeting(let sessionID):
            if let session = meetingRecorderController.pastSessions.first(where: { $0.id == sessionID }) {
                MeetingDetailOverlay(
                    session: session,
                    onDelete: {
                        meetingRecorderController.deleteSession(session)
                        activeModal = nil
                    },
                    onClose: { activeModal = nil }
                )
                .transition(modalTransition)
            }

        case .note(let note):
            NoteDetailOverlay(
                note: note,
                onDelete: {
                    notesController.delete(note)
                    activeModal = nil
                },
                onClose: { activeModal = nil },
                onSave: { newText in
                    notesController.update(note, text: newText)
                    if case .note(var current) = activeModal, current.id == note.id {
                        current.text = newText
                        activeModal = .note(current)
                    }
                }
            )
            .transition(modalTransition)

        case nil:
            EmptyView()
        }
    }

    private var modalTransition: AnyTransition {
        reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96))
    }

    @ViewBuilder
    private var persistentLiveBanner: some View {
        if meetingRecorderController.isRecording && selectedTab != .meetings {
            VStack(spacing: 0) {
                Divider()
                    .overlay(Theme.divider)
                HStack(spacing: 10) {
                    Circle()
                        .fill(Theme.danger)
                        .frame(width: 7, height: 7)
                    if meetingRecorderController.activeTranscriber?.transcript.isEmpty ?? true {
                        TranscribingIndicatorView()
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Text(meetingRecorderController.activeTranscriber?.transcript ?? "")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.secondaryText)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    Button("Stop") {
                        meetingRecorderController.toggleManually()
                    }
                    .buttonStyle(PillButtonStyle())
                    .font(Theme.Typography.pillLabel)
                    .foregroundStyle(Theme.danger)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        Theme.danger.opacity(0.16),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                }
                .padding(.horizontal, 20)
                .frame(height: 48)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch selectedTab {
        case .clipboard:
            ClipboardTabView(monitor: clipboardMonitor, searchText: searchText)
        case .screenshots:
            HorizontalCardShelf(
                items: filteredScreenshotItems,
                emptySystemImage: !searchText.isEmpty ? "magnifyingglass" : "camera.viewfinder",
                emptyTitle: !searchText.isEmpty ? "No matches" : "No screenshots today",
                emptySubtitle: !searchText.isEmpty ? "Try a different search" : "⌘⇧5 to capture one"
            ) { item in
                ScreenshotCardView(
                    item: item,
                    extractionState: screenshotMonitor.extractionStates[item.url],
                    onDelete: { screenshotMonitor.delete(item) },
                    onExtractText: {
                        activeModal = .screenshotExtraction(item)
                        beginExtraction(for: item)
                    }
                )
            }
        case .meetings:
            MeetingsTabView(
                controller: meetingRecorderController,
                searchText: searchText,
                onExpandSession: { session in
                    activeModal = .meeting(session.id)
                },
                onDeleteSession: { session in
                    meetingRecorderController.deleteSession(session)
                    if case .meeting(let id) = activeModal, id == session.id {
                        activeModal = nil
                    }
                }
            )
        case .notes:
            NotesTabView(
                controller: notesController,
                searchText: searchText,
                onExpandNote: { note in
                    activeModal = .note(note)
                },
                onDeleteNote: { note in
                    notesController.delete(note)
                    if case .note(let current) = activeModal, current.id == note.id {
                        activeModal = nil
                    }
                }
            )
        case .compress:
            CompressTabView(controller: imageCompressorController, searchText: searchText)
        case .claudeSessions:
            ClaudeSessionsTabView(controller: claudeSessionsController, searchText: searchText)
        case .settings:
            SettingsTabView(
                aiSettings: meetingRecorderController.aiSettings,
                apiKeyStore: meetingRecorderController.apiKeyStore,
                permissions: meetingRecorderController.permissions,
                compressionSettings: imageCompressorController.settings,
                notchState: notchState,
                onCheckForUpdates: onCheckForUpdates
            )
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
        case .compress:
            imageCompressorController.clear()
        case .screenshots, .meetings, .settings, .claudeSessions:
            break
        }
    }
}
