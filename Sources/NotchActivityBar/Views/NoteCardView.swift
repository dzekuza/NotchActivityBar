import AppKit
import SwiftUI

struct NoteCardView: View {
    let note: NoteItem
    let onDelete: () -> Void
    var onExpand: () -> Void = {}

    @State private var isHovering = false
    @State private var showCopiedConfirmation = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ActivityCardShell(
            isHovering: isHovering,
            deleteLabel: "Delete note",
            onTap: onExpand,
            onDelete: onDelete,
            onHoverChange: { isHovering = $0 },
            artwork: {
                Theme.cardBackground
                    .overlay(alignment: .topLeading) {
                        Text(note.text)
                            .font(Theme.Typography.cardBody)
                            .foregroundStyle(Theme.primaryText)
                            .lineLimit(5)
                            .padding(10)
                    }
                    .overlay(alignment: .bottomTrailing) {
                        if isHovering {
                            HStack(spacing: 6) {
                                if showCopiedConfirmation {
                                    Text("Copied")
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundStyle(Theme.onMedia)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 4)
                                        .background(Capsule().fill(Theme.overlayChipBackground))
                                        .transition(.opacity)
                                }
                                OverlayChipButton(
                                    systemImage: "doc.on.doc",
                                    accessibilityLabel: "Copy note",
                                    action: copyToClipboard
                                )
                                OverlayChipButton(
                                    systemImage: "arrow.up.left.and.arrow.down.right",
                                    accessibilityLabel: "Expand note",
                                    action: onExpand
                                )
                            }
                            .padding(6)
                            .transition(.opacity)
                        }
                    }
            },
            footer: {
                HStack(spacing: 6) {
                    Image(systemName: "note.text")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.secondaryText)
                    Text("Note")
                        .font(Theme.Typography.cardTitle)
                        .foregroundStyle(Theme.primaryText.opacity(0.85))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(note.relativeTime)
                        .font(Theme.Typography.cardMeta)
                        .foregroundStyle(Theme.tertiaryText)
                }
            }
        )
        .animation(Theme.Motion.springInteractive(reduceMotion: reduceMotion), value: showCopiedConfirmation)
        .contextMenu {
            Button("Copy", action: copyToClipboard)
            Button("Open", action: onExpand)
            Divider()
            Button("Delete", role: .destructive, action: onDelete)
        }
    }

    private func copyToClipboard() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(note.text, forType: .string)

        showCopiedConfirmation = true
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            showCopiedConfirmation = false
        }
    }
}
