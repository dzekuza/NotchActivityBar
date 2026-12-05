import SwiftUI

/// Shared card container used by Clipboard, Screenshot, Meeting, and Note cards.
/// Provides consistent rounded-top artwork clipping, footer framing, hover border,
/// pointer-down press scale, and top-trailing delete chip.
struct ActivityCardShell<Artwork: View, Footer: View, TopLeadingOverlay: View, TopTrailingExtras: View>: View {
    let isHovering: Bool
    var fileDrag: FileDrag?
    let deleteLabel: String
    let onTap: () -> Void
    let onDelete: () -> Void
    let onHoverChange: (Bool) -> Void
    @ViewBuilder let artwork: () -> Artwork
    @ViewBuilder let footer: () -> Footer
    @ViewBuilder let topLeadingOverlay: () -> TopLeadingOverlay
    @ViewBuilder let topTrailingExtras: () -> TopTrailingExtras

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        isHovering: Bool,
        fileDrag: FileDrag? = nil,
        deleteLabel: String,
        onTap: @escaping () -> Void,
        onDelete: @escaping () -> Void,
        onHoverChange: @escaping (Bool) -> Void,
        @ViewBuilder artwork: @escaping () -> Artwork,
        @ViewBuilder footer: @escaping () -> Footer,
        @ViewBuilder topLeadingOverlay: @escaping () -> TopLeadingOverlay = { EmptyView() },
        @ViewBuilder topTrailingExtras: @escaping () -> TopTrailingExtras = { EmptyView() }
    ) {
        self.isHovering = isHovering
        self.fileDrag = fileDrag
        self.deleteLabel = deleteLabel
        self.onTap = onTap
        self.onDelete = onDelete
        self.onHoverChange = onHoverChange
        self.artwork = artwork
        self.footer = footer
        self.topLeadingOverlay = topLeadingOverlay
        self.topTrailingExtras = topTrailingExtras
    }

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 0) {
                artwork()
                    .frame(width: Theme.cardWidth, height: Theme.cardImageHeight)
                    .clipShape(
                        UnevenRoundedRectangle(
                            topLeadingRadius: Theme.cardCornerRadius,
                            topTrailingRadius: Theme.cardCornerRadius,
                            style: .continuous
                        )
                    )

                footer()
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .frame(width: Theme.cardWidth, alignment: .leading)
            }
            .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: Theme.cardCornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius, style: .continuous)
                    .strokeBorder(isHovering ? Theme.cardBorderHover : Theme.cardBorderDefault, lineWidth: 1)
            }
        }
        .buttonStyle(CardPressButtonStyle(isHovering: isHovering))
        // Under the corner chips, so those stay clickable.
        .overlay {
            if let fileDrag {
                FileDragArea(file: fileDrag, onClick: onTap)
            }
        }
        .overlay(alignment: .topTrailing) {
            if isHovering {
                HStack(spacing: 4) {
                    topTrailingExtras()
                    OverlayChipButton(
                        systemImage: "xmark",
                        accessibilityLabel: deleteLabel,
                        action: onDelete
                    )
                }
                .padding(6)
                .transition(.opacity)
            }
        }
        .overlay(alignment: .topLeading) {
            topLeadingOverlay()
                .padding(6)
        }
        .animation(Theme.Motion.springInteractive(reduceMotion: reduceMotion), value: isHovering)
        .onHover(perform: onHoverChange)
    }
}
