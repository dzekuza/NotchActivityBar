import SwiftUI

/// The closed notch's row while the screen is being recorded.
struct ScreenRecordingStripView: View {
    let startedAt: Date
    let onStop: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            PulsingRecordDot()
            Text("Screen \(Text(startedAt, style: .timer))")
                .font(.system(size: 12, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(Theme.onMedia)
                .frame(maxWidth: .infinity, alignment: .leading)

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
