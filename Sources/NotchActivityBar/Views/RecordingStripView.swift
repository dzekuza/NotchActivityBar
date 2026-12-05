import SwiftUI

/// The row the closed notch grows below the eyes while recording: the live
/// transcript as a marquee, the language switch and a Stop button.
struct RecordingStripView: View {
    let transcript: String
    let language: RecordingLanguage?
    let onSelectLanguage: (String) -> Void
    let onStop: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            PulsingRecordDot()
            TranscriptMarquee(text: transcript)

            if let language {
                RecordingLanguageMenu(language: language, onSelect: onSelectLanguage)
            }

            Button(action: onStop) {
                Text("Stop")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.onMedia)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Theme.onNotchChipBackground))
            }
            .buttonStyle(PillButtonStyle())
        }
        .padding(.horizontal, 20)
        .frame(height: Theme.recordingStripHeight, alignment: .top)
    }
}
