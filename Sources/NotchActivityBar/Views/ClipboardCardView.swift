import SwiftUI

struct ClipboardCardView: View {
    let item: ClipboardItem
    let onCopy: () -> Void
    let onDelete: () -> Void

    @State private var isHovering = false
    @State private var justCopied = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ActivityCardShell(
            isHovering: isHovering,
            deleteLabel: "Delete clipboard item",
            onTap: copy,
            onDelete: onDelete,
            onHoverChange: { isHovering = $0 },
            artwork: { contentArea },
            footer: { footerArea }
        )
    }

    private var footerArea: some View {
        HStack(spacing: 6) {
            Image(systemName: item.iconSystemName)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Theme.secondaryText)
            Text(metaLabel)
                .font(Theme.Typography.cardTitle)
                .foregroundStyle(Theme.primaryText.opacity(0.85))
                .lineLimit(1)
            Spacer(minLength: 4)
            if justCopied {
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Theme.amber)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.5).combined(with: .opacity))
            } else {
                Text(item.relativeTime)
                    .font(Theme.Typography.cardMeta)
                    .foregroundStyle(Theme.tertiaryText)
                    .transition(.opacity)
            }
        }
    }

    @ViewBuilder
    private var contentArea: some View {
        switch item.kind {
        case .color:
            (item.swatchColor ?? Theme.cardBackground)
                .overlay(alignment: .topLeading) {
                    Text(item.title)
                        .font(Theme.Typography.cardBody)
                        .foregroundStyle(Theme.text(on: item.swatchColor))
                        .padding(10)
                }
        case .image:
            if let thumbnail = item.thumbnail {
                Image(nsImage: thumbnail)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: Theme.cardWidth, height: Theme.cardImageHeight)
                    .clipped()
            } else {
                Theme.cardBackground
                    .overlay { Image(systemName: "photo").foregroundStyle(Theme.tertiaryText) }
            }
        case .link:
            linkContentArea
        case .text:
            Theme.cardBackground
                .overlay(alignment: .topLeading) {
                    Text(item.title)
                        .font(Theme.Typography.cardBody)
                        .foregroundStyle(Theme.primaryText)
                        .lineLimit(5)
                        .padding(10)
                }
        }
    }

    @ViewBuilder
    private var linkContentArea: some View {
        if let thumbnail = item.thumbnail {
            ZStack(alignment: .bottomLeading) {
                Image(nsImage: thumbnail)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: Theme.cardWidth, height: Theme.cardImageHeight)
                    .clipped()

                LinearGradient(
                    colors: [Theme.mediaScrim.opacity(0.75), .clear],
                    startPoint: .bottom,
                    endPoint: .top
                )
                .frame(height: 64)

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.linkPreviewTitle ?? item.linkHost ?? item.title)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.onMedia)
                        .lineLimit(2)
                    if let host = item.linkHost {
                        Text(host)
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(Theme.onMedia.opacity(0.75))
                            .lineLimit(1)
                    }
                }
                .padding(10)
            }
        } else {
            Theme.cardBackground
                .overlay(alignment: .topLeading) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: "link")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(Theme.amber)
                            Spacer()
                            if !item.linkFetchFailed {
                                ProgressView()
                                    .controlSize(.small)
                            }
                        }
                        Text(item.title)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.primaryText)
                            .lineLimit(3)
                    }
                    .padding(10)
                }
        }
    }

    private var metaLabel: String {
        switch item.kind {
        case .color: "Color"
        case .image: "Image"
        case .link: "Link"
        case .text: "Text"
        }
    }

    private func copy() {
        onCopy()
        withAnimation(Theme.Motion.springInteractive(reduceMotion: reduceMotion)) { justCopied = true }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            withAnimation(Theme.Motion.springInteractive(reduceMotion: reduceMotion)) { justCopied = false }
        }
    }
}
