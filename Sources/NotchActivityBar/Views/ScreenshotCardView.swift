import AppKit
import SwiftUI

struct ScreenshotCardView: View {
    let item: ScreenshotItem
    let extractionState: ScreenshotExtractionState?
    let onDelete: () -> Void
    let onExtractText: () -> Void

    @State private var isHovering = false
    @State private var didCopy = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ActivityCardShell(
            isHovering: isHovering,
            deleteLabel: "Delete screenshot",
            onTap: { NSWorkspace.shared.open(item.url) },
            onDelete: onDelete,
            onHoverChange: { isHovering = $0 },
            artwork: {
                ZStack {
                    Theme.cardBackground
                    if let thumbnail = item.thumbnail {
                        Image(nsImage: thumbnail)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else {
                        ProgressView().controlSize(.small)
                    }
                }
            },
            footer: {
                HStack(spacing: 6) {
                    Image(systemName: "camera.viewfinder")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.secondaryText)
                    Text(item.appName)
                        .font(Theme.Typography.cardTitle)
                        .foregroundStyle(Theme.primaryText.opacity(0.85))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(item.relativeTime)
                        .font(Theme.Typography.cardMeta)
                        .foregroundStyle(Theme.tertiaryText)
                }
            },
            topLeadingOverlay: {
                if isHovering || extractionState != nil {
                    OverlayChipButton(
                        systemImage: "text.viewfinder",
                        accessibilityLabel: "Extract text and links",
                        helpText: "Extract text and links",
                        isLoading: extractionState == .loading,
                        action: onExtractText
                    )
                    .transition(.opacity)
                }
            },
            topTrailingExtras: {
                OverlayChipButton(
                    systemImage: didCopy ? "checkmark" : "doc.on.doc",
                    accessibilityLabel: "Copy screenshot",
                    helpText: "Copy screenshot",
                    action: copyImage
                )
            }
        )
        .animation(Theme.Motion.springInteractive(reduceMotion: reduceMotion), value: didCopy)
        .draggable(item.url) {
            if let thumbnail = item.thumbnail {
                Image(nsImage: thumbnail)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: Theme.cardWidth, height: Theme.cardImageHeight)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.cardCornerRadius, style: .continuous))
            }
        }
    }

    /// Puts the picture itself on the pasteboard, with the file reference
    /// behind it. Order is the preference order pasting apps see: a chat or a
    /// document takes the image, while Finder and anything wanting a file
    /// still gets the original off disk rather than a re-encoded copy.
    private func copyImage() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()

        var objects: [NSPasteboardWriting] = []
        if let image = NSImage(contentsOf: item.url) {
            objects.append(image)
        }
        objects.append(item.url as NSURL)
        pasteboard.writeObjects(objects)

        didCopy = true
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            didCopy = false
        }
    }
}
