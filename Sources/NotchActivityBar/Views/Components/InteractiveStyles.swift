import SwiftUI

/// Instant pointer-down press feedback for capsule/pill buttons.
struct PillButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var pressedScale: CGFloat = 0.96

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1.0)
            .opacity(configuration.isPressed ? 0.82 : 1.0)
            .animation(Theme.Motion.springInteractive(reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

/// Instant pointer-down press feedback for circular icon buttons.
struct IconCircleButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1.0)
            .opacity(configuration.isPressed ? 0.78 : 1.0)
            .animation(Theme.Motion.springInteractive(reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

/// Instant pointer-down + hover feedback for activity cards.
struct CardPressButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let isHovering: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : (isHovering ? 1.02 : 1.0))
            .animation(
                Theme.Motion.springInteractive(reduceMotion: reduceMotion),
                value: configuration.isPressed
            )
            .animation(
                Theme.Motion.springInteractive(reduceMotion: reduceMotion),
                value: isHovering
            )
    }
}

/// Small circular dark chip overlaid on card corners (delete, copy, expand, OCR).
struct OverlayChipButton: View {
    let systemImage: String
    var accessibilityLabel: String
    var helpText: String?
    var isLoading: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if isLoading {
                    ProgressView()
                        .controlSize(.mini)
                } else {
                    Image(systemName: systemImage)
                        .font(.system(size: 9, weight: .bold))
                }
            }
            .foregroundStyle(Theme.onMedia)
            .frame(width: 18, height: 18)
            .background(Circle().fill(Theme.overlayChipBackground))
        }
        .buttonStyle(IconCircleButtonStyle())
        .accessibilityLabel(accessibilityLabel)
        .modifier(OptionalHelpModifier(helpText: helpText))
    }
}

private struct OptionalHelpModifier: ViewModifier {
    let helpText: String?

    func body(content: Content) -> some View {
        if let helpText {
            content.help(helpText)
        } else {
            content
        }
    }
}
