import AppKit
import AVFoundation
import SwiftUI

struct ScreenRecordingCardView: View {
    let recording: ScreenRecording
    let onTrash: () -> Void

    @State private var thumbnail: NSImage?

    var body: some View {
        Button {
            NSWorkspace.shared.open(recording.url)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                ZStack {
                    Theme.cardBackground
                    if let thumbnail {
                        Image(nsImage: thumbnail)
                            .resizable()
                            .scaledToFill()
                    }
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 26))
                        .foregroundStyle(Theme.onMedia, Theme.overlayChipBackground)
                }
                .frame(width: Theme.cardWidth, height: Theme.cardImageHeight)
                .clipShape(RoundedRectangle(cornerRadius: Theme.rowCornerRadius, style: .continuous))

                Text(recording.createdAt.formatted(date: .abbreviated, time: .shortened))
                    .font(Theme.Typography.cardTitle)
                    .foregroundStyle(Theme.primaryText)
                Text(recording.bytes.formatted(.byteCount(style: .file)))
                    .font(Theme.Typography.cardMeta)
                    .foregroundStyle(Theme.secondaryText)
            }
            .frame(width: Theme.cardWidth, alignment: .leading)
        }
        .buttonStyle(PillButtonStyle(pressedScale: 0.97))
        .overlay {
            FileDragArea(file: FileDrag(url: recording.url, preview: thumbnail)) {
                NSWorkspace.shared.open(recording.url)
            }
        }
        .contextMenu {
            Button("Show in Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([recording.url])
            }
            Button("Move to Trash", role: .destructive, action: onTrash)
        }
        .task(id: recording.bytes) {
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: recording.url))
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: Theme.cardWidth * 3, height: Theme.cardImageHeight * 3)
            if let image = try? await generator.image(at: .zero).image {
                thumbnail = NSImage(cgImage: image, size: .zero)
            }
        }
    }
}
