import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct CompressTabView: View {
    let controller: ImageCompressorController
    var searchText: String = ""

    @State private var isDropTargeted = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var filteredItems: [CompressedImageItem] {
        guard !searchText.isEmpty else { return controller.items }
        return controller.items.filter { $0.fileName.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            controlsRow
            dropZone
            HorizontalCardShelf(
                items: filteredItems,
                emptySystemImage: !searchText.isEmpty ? "magnifyingglass" : "photo.stack",
                emptyTitle: !searchText.isEmpty ? "No matches" : "Drop images above to compress",
                emptySubtitle: !searchText.isEmpty ? "Try a different search" : "Replaces original images in the same folder"
            ) { item in
                CompressedImageCardView(
                    item: item,
                    onReveal: {
                        if case .done(let outputURL, _) = item.status {
                            NSWorkspace.shared.activateFileViewerSelecting([outputURL])
                        }
                    },
                    onDelete: { controller.remove(item) }
                )
            }
        }
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            controller.compressDroppedProviders(providers)
            return true
        }
    }

    private var controlsRow: some View {
        HStack(spacing: 6) {
            ForEach(CompressionPreset.allCases) { preset in
                let isSelected = controller.preset == preset
                Button {
                    controller.preset = preset
                } label: {
                    Text(preset.rawValue)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(isSelected ? Theme.activeTabText : Theme.inactiveTabText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule().fill(isSelected ? Theme.activeTabBackground : Theme.inactiveTabBackground)
                        )
                }
                .buttonStyle(PillButtonStyle())
            }

            Button {
                controller.overwriteOriginals.toggle()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: controller.overwriteOriginals ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 10, weight: .semibold))
                    Text("Overwrite")
                        .font(.system(size: 11, weight: .medium))
                }
                .foregroundStyle(controller.overwriteOriginals ? Theme.amber : Theme.inactiveTabText)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    Capsule().fill(
                        controller.overwriteOriginals
                            ? Theme.amber.opacity(0.16)
                            : Theme.inactiveTabBackground
                    )
                )
            }
            .buttonStyle(PillButtonStyle())
            .help("Replace original files instead of saving -compressed copies")

            Spacer(minLength: 8)

            if controller.totalSavedBytes > 0 {
                Text("Saved \(ByteCountFormatter.string(fromByteCount: controller.totalSavedBytes, countStyle: .file))")
                    .font(.system(size: 11, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Theme.amber)
            }
        }
        .padding(.horizontal, 20)
        .animation(Theme.Motion.springInteractive(reduceMotion: reduceMotion), value: controller.preset)
        .animation(Theme.Motion.springInteractive(reduceMotion: reduceMotion), value: controller.overwriteOriginals)
    }

    private var dropZone: some View {
        HStack(spacing: 12) {
            Image(systemName: isDropTargeted ? "arrow.down.circle.fill" : "photo.badge.arrow.down")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(isDropTargeted ? Theme.amber : Theme.secondaryText)

            VStack(alignment: .leading, spacing: 2) {
                Text(isDropTargeted ? "Release to compress" : "Drag & drop images or folders here")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.primaryText)
                Text(controller.overwriteOriginals
                     ? "Replaces originals in place (\(Int(controller.preset.quality * 100))% quality)"
                     : "Saves -compressed copies in the same folder (\(Int(controller.preset.quality * 100))% quality)")
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.secondaryText)
            }

            Spacer(minLength: 8)

            Button("Choose Files…", action: chooseFiles)
                .buttonStyle(PillButtonStyle())
                .font(Theme.Typography.pillLabel)
                .foregroundStyle(Theme.primaryText)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(Theme.inactiveTabBackground))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: Theme.rowCornerRadius, style: .continuous)
                .fill(isDropTargeted ? Theme.amber.opacity(0.10) : Theme.cardBackground)
        )
        .overlay {
            RoundedRectangle(cornerRadius: Theme.rowCornerRadius, style: .continuous)
                .strokeBorder(
                    isDropTargeted ? Theme.amber : Theme.cardBorderDefault,
                    style: StrokeStyle(lineWidth: isDropTargeted ? 1.5 : 1, dash: isDropTargeted ? [] : [5, 4])
                )
        }
        .scaleEffect(isDropTargeted ? 1.01 : 1.0)
        .animation(Theme.Motion.springInteractive(reduceMotion: reduceMotion), value: isDropTargeted)
        .padding(.horizontal, 20)
    }

    private func chooseFiles() {
        NotchPanelHold.acquire()
        defer { NotchPanelHold.release() }

        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.image, .folder]
        panel.prompt = "Compress"

        guard panel.runModal() == .OK else { return }
        controller.compressURLs(panel.urls)
    }
}

private struct CompressedImageCardView: View {
    let item: CompressedImageItem
    let onReveal: () -> Void
    let onDelete: () -> Void

    @State private var isHovering = false

    var body: some View {
        ActivityCardShell(
            isHovering: isHovering,
            deleteLabel: "Remove compressed item",
            onTap: onReveal,
            onDelete: onDelete,
            onHoverChange: { isHovering = $0 },
            artwork: {
                ZStack(alignment: .bottomLeading) {
                    Theme.cardBackground
                    if let thumbnail = item.thumbnail {
                        Image(nsImage: thumbnail)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else {
                        Image(systemName: "photo")
                            .foregroundStyle(Theme.tertiaryText)
                    }

                    LinearGradient(
                        colors: [Theme.mediaScrim.opacity(0.72), .clear],
                        startPoint: .bottom,
                        endPoint: .top
                    )
                    .frame(height: 54)

                    statusBadge
                        .padding(8)
                }
            },
            footer: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.down.right.and.arrow.up.left")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.secondaryText)
                    Text(item.fileName)
                        .font(Theme.Typography.cardTitle)
                        .foregroundStyle(Theme.primaryText.opacity(0.85))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 4)
                    if let saved = item.savedPercent {
                        Text("-\(saved)%")
                            .font(Theme.Typography.cardMeta)
                            .foregroundStyle(Theme.amber)
                    }
                }
            }
        )
        .help("Click to reveal in Finder")
    }

    @ViewBuilder
    private var statusBadge: some View {
        switch item.status {
        case .compressing:
            HStack(spacing: 4) {
                ProgressView().controlSize(.mini)
                Text("Compressing…")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Theme.onMedia)
            }
        case .done(_, let compressedBytes):
            let before = ByteCountFormatter.string(fromByteCount: item.originalBytes, countStyle: .file)
            let after = ByteCountFormatter.string(fromByteCount: compressedBytes, countStyle: .file)
            Text("\(before) → \(after)")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Theme.onMedia)
                .lineLimit(1)
        case .failed(let message):
            Text(message)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(Theme.danger)
                .lineLimit(2)
        }
    }
}
