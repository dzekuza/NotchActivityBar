import SwiftUI

struct MeetingCardView: View {
    let session: MeetingSession
    let onDelete: () -> Void
    let onExpand: () -> Void

    @State private var isHovering = false

    private var previewText: String {
        if let summary = session.displaySummary {
            return summary
        }
        return session.transcript.isEmpty ? "No transcript" : session.transcript
    }

    var body: some View {
        ActivityCardShell(
            isHovering: isHovering,
            deleteLabel: "Delete meeting",
            onTap: onExpand,
            onDelete: onDelete,
            onHoverChange: { isHovering = $0 },
            artwork: {
                Theme.cardBackground
                    .overlay(alignment: .topLeading) {
                        VStack(alignment: .leading, spacing: 8) {
                            Image(systemName: "waveform")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(Theme.amber)
                            Text(previewText)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Theme.primaryText)
                                .lineLimit(4)
                        }
                        .padding(10)
                    }
            },
            footer: {
                HStack(spacing: 6) {
                    Text(session.title)
                        .font(Theme.Typography.cardTitle)
                        .foregroundStyle(Theme.primaryText.opacity(0.85))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(session.durationLabel)
                        .font(Theme.Typography.cardMeta)
                        .foregroundStyle(Theme.tertiaryText)
                }
            }
        )
        .contextMenu {
            Button("Open", action: onExpand)
            Button("Delete", role: .destructive, action: onDelete)
        }
    }
}
