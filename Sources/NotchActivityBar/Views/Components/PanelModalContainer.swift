import SwiftUI

/// Shared modal overlay shell for Screenshot Extraction, Meeting Detail, and Note Detail.
/// Renders a full-panel scrim, Escape-key dismissal, consistent header chrome, and
/// materialization-friendly surface styling.
struct PanelModalContainer<HeaderLeading: View, HeaderTrailing: View, Content: View>: View {
    let onClose: () -> Void
    @ViewBuilder let headerLeading: () -> HeaderLeading
    @ViewBuilder let headerTrailing: () -> HeaderTrailing
    @ViewBuilder let content: () -> Content

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            Theme.modalScrim
                .contentShape(Rectangle())
                .onTapGesture(perform: onClose)

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    headerLeading()
                    Spacer(minLength: 8)
                    headerTrailing()
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 10)

                content()
            }
            .frame(width: Theme.expandedWidth - 120)
            .background {
                if reduceTransparency {
                    RoundedRectangle(cornerRadius: Theme.cardCornerRadius, style: .continuous)
                        .fill(Theme.panelBackground)
                } else {
                    RoundedRectangle(cornerRadius: Theme.cardCornerRadius, style: .continuous)
                        .fill(.regularMaterial)
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.cardCornerRadius, style: .continuous)
                                .fill(Theme.panelTranslucentTint)
                        )
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius, style: .continuous)
                    .strokeBorder(Theme.cardBorderHover, lineWidth: 1)
            }
            .shadow(color: Theme.mediaScrim.opacity(0.28), radius: 20, y: 8)
        }
        .onKeyPress(.escape) {
            onClose()
            return .handled
        }
    }
}

/// Standard 22×22 circular button used in `PanelModalContainer` headers.
struct ModalHeaderIconButton: View {
    let systemImage: String
    var tint: Color = Theme.primaryText
    let accessibilityLabel: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 22, height: 22)
                .background(Circle().fill(Theme.overlayButtonBackground))
        }
        .buttonStyle(IconCircleButtonStyle())
        .accessibilityLabel(accessibilityLabel)
    }
}
