import SwiftUI

/// One line of live transcript running right to left: new words enter at the
/// trailing edge and push older ones out past the leading edge.
struct TranscriptMarquee: View {
    let text: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let window = Self.window(of: text)

        if window.text.isEmpty {
            PillListeningIndicator()
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: 16)
                .overlay(alignment: .trailing) {
                    Text(window.text)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.onMedia)
                        .lineLimit(1)
                        .fixedSize()
                        // A new window is a new view, so dropping old words
                        // doesn't animate as the line sliding backwards.
                        .id(window.start)
                        .transition(.identity)
                        .animation(reduceMotion ? nil : .linear(duration: 0.5), value: window.text)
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
        }
    }

    /// The tail of the transcript worth laying out. Its start moves in steps of
    /// 100 characters, so between steps the text only ever grows at the end.
    static func window(of transcript: String) -> (start: Int, text: String) {
        let line = transcript
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        let start = max(line.count - 200, 0) / 100 * 100
        return (start, String(line.dropFirst(start)))
    }
}
