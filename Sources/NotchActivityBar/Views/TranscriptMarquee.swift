import SwiftUI

/// One line of live transcript running right to left: each new word fades in at
/// the trailing edge and pushes older ones out past the leading edge.
struct TranscriptMarquee: View {
    let text: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let words = TranscriptWord.latest(in: text)

        if words.isEmpty {
            PillListeningIndicator()
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: 18)
                .overlay(alignment: .trailing) {
                    HStack(spacing: 3) {
                        ForEach(words) { word in
                            Text(word.text)
                                .contentTransition(.opacity)
                                .transition(WordAppearTransition())
                        }
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.onMedia)
                    .lineLimit(1)
                    .fixedSize()
                    .animation(reduceMotion ? nil : .smooth(duration: 0.35), value: words)
                }
                .clipped()
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0),
                            .init(color: Theme.mediaScrim, location: 0.12),
                            .init(color: Theme.mediaScrim, location: 1),
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .accessibilityElement()
                .accessibilityLabel(words.map(\.text).joined(separator: " "))
        }
    }
}

private struct WordAppearTransition: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .opacity(phase.isIdentity ? 1 : 0)
            .blur(radius: phase.isIdentity ? 0 : 4)
            .offset(y: phase.isIdentity ? 0 : 5)
    }
}
