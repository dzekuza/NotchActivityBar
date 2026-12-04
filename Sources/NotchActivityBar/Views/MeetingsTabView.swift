import SwiftUI

struct MeetingsTabView: View {
    let controller: MeetingRecorderController
    var searchText: String = ""
    let onExpandSession: (MeetingSession) -> Void
    let onDeleteSession: (MeetingSession) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let liveTranscriptBottomID = "live-transcript-bottom"

    private var filteredSessions: [MeetingSession] {
        guard !searchText.isEmpty else { return controller.pastSessions }
        return controller.pastSessions.filter {
            $0.title.localizedCaseInsensitiveContains(searchText) ||
            $0.transcript.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header

            if controller.isRecording {
                liveCard
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }

            if let error = controller.lastError {
                banner(error, tint: Theme.danger, icon: "exclamationmark.octagon.fill", fix: missingPermission)
            }

            if let warning = controller.lastWarning {
                banner(warning, tint: Theme.amber, icon: "exclamationmark.triangle.fill", fix: missingPermission)
            }

            HorizontalCardShelf(
                items: filteredSessions,
                emptySystemImage: !searchText.isEmpty ? "magnifyingglass" : "waveform",
                emptyTitle: !searchText.isEmpty ? "No matches" : "No meetings recorded yet",
                emptySubtitle: !searchText.isEmpty ? "Try a different search" : "Recording starts automatically when a call is detected"
            ) { session in
                MeetingCardView(
                    session: session,
                    onDelete: { onDeleteSession(session) },
                    onExpand: { onExpandSession(session) }
                )
            }
        }
        .animation(Theme.Motion.springDefault(reduceMotion: reduceMotion), value: controller.isRecording)
        .animation(Theme.Motion.springDefault(reduceMotion: reduceMotion), value: controller.lastError)
        .animation(Theme.Motion.springDefault(reduceMotion: reduceMotion), value: controller.lastWarning)
        .padding(.bottom, 16)
    }

    private var missingPermission: PermissionsController.Kind? {
        controller.permissions.blockingIssues.first
    }

    private func banner(
        _ message: String,
        tint: Color,
        icon: String,
        fix: PermissionsController.Kind?
    ) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(tint)
            Text(message)
                .font(.system(size: 11))
                .foregroundStyle(tint)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 8)

            if let fix {
                Button {
                    controller.permissions.request(fix)
                } label: {
                    Text(controller.permissions.status(for: fix) == .notDetermined ? "Allow…" : "Open Settings…")
                        .font(Theme.Typography.pillLabel)
                        .foregroundStyle(Theme.primaryText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Theme.inactiveTabBackground))
                }
                .buttonStyle(PillButtonStyle())
                .accessibilityLabel("Grant \(fix.title) access")
            }
        }
        .padding(.horizontal, 20)
        .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
    }

    private var header: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(controller.isAutoDetectEnabled ? Theme.amber : Theme.tertiaryText)
                .frame(width: 6, height: 6)
            Text(controller.isAutoDetectEnabled ? "Auto-recording calls" : "Auto-detect off")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.secondaryText)

            Spacer()

            Button(controller.isRecording ? "Stop" : "Record Now") {
                withAnimation(Theme.Motion.springSnappy(reduceMotion: reduceMotion)) {
                    controller.toggleManually()
                }
            }
            .buttonStyle(PillButtonStyle())
            .font(Theme.Typography.pillLabel)
            .foregroundStyle(controller.isRecording ? Theme.danger : Theme.primaryText)
            .contentTransition(.interpolate)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(Theme.inactiveTabBackground))
            .animation(Theme.Motion.springSnappy(reduceMotion: reduceMotion), value: controller.isRecording)
        }
        .padding(.horizontal, 20)
    }

    private var liveCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Circle()
                    .fill(Theme.danger)
                    .frame(width: 8, height: 8)
                Text("Recording…")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.danger)
            }

            if controller.liveSegments.isEmpty {
                TranscribingIndicatorView()
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        TranscriptSegmentsView(
                            segments: controller.liveSegments,
                            textSize: 12,
                            isSelectable: false
                        )
                        .padding(.trailing, 4)
                        .id(liveTranscriptBottomID)
                    }
                    .frame(height: 76)
                    .onChange(of: controller.liveSegments) {
                        proxy.scrollTo(liveTranscriptBottomID, anchor: .bottom)
                    }
                }
            }
        }
        .padding(12)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: Theme.cardCornerRadius, style: .continuous))
        .padding(.horizontal, 20)
    }
}
