import AppKit
import SwiftUI

/// Full transcript for one recorded meeting. The card only ever shows a
/// four-line preview, so this is the only place the text is actually readable.
/// Read-only — unlike `NoteDetailOverlay` there's nothing here to edit.
struct MeetingDetailOverlay: View {
    let session: MeetingSession
    let onDelete: () -> Void
    let onClose: () -> Void

    @State private var showCopiedConfirmation = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var summary: String? {
        session.displaySummary
    }

    private var transcript: String {
        session.transcript.isEmpty ? "No transcript" : session.transcript
    }

    var body: some View {
        PanelModalContainer(onClose: onClose) {
            Image(systemName: "waveform")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.amber)
            Text(session.title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)
            Text(session.durationLabel)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Theme.tertiaryText)
        } headerTrailing: {
            if showCopiedConfirmation {
                Text("Copied")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.secondaryText)
                    .transition(.opacity)
            }
            ModalHeaderIconButton(systemImage: "doc.on.doc", accessibilityLabel: "Copy transcript", action: copyToClipboard)
            ModalHeaderIconButton(systemImage: "trash", tint: Theme.danger, accessibilityLabel: "Delete meeting", action: onDelete)
            ModalHeaderIconButton(systemImage: "xmark", accessibilityLabel: "Close", action: onClose)
        } content: {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let summary {
                        section(title: "Summary", text: summary)
                    }
                    if let segments = session.segments, !segments.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            if summary != nil {
                                Text("Transcript")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(Theme.tertiaryText)
                                    .textCase(.uppercase)
                            }
                            TranscriptSegmentsView(segments: segments)
                        }
                    } else {
                        section(title: summary == nil ? nil : "Transcript", text: transcript)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
            .frame(maxHeight: min(Theme.expandedMaxHeight - 80, 320))
        }
        .animation(Theme.Motion.springInteractive(reduceMotion: reduceMotion), value: showCopiedConfirmation)
    }

    private func section(title: String?, text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title {
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.tertiaryText)
                    .textCase(.uppercase)
            }
            Text(text)
                .font(Theme.Typography.modalBody)
                .foregroundStyle(Theme.primaryText)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func copyToClipboard() {
        let text = summary.map { "\($0)\n\n\(transcript)" } ?? transcript
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)

        showCopiedConfirmation = true
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            showCopiedConfirmation = false
        }
    }
}
