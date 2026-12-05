import SwiftUI

struct ScreenRecordControls: View {
    @Bindable var controller: ScreenRecordingController
    let onRecord: (ScreenRecordingTarget) -> Void

    var body: some View {
        HStack(spacing: 8) {
            if let startedAt = controller.recordingStartedAt {
                Circle()
                    .fill(Theme.danger)
                    .frame(width: 7, height: 7)
                Text("Recording \(Text(startedAt, style: .timer))")
                    .font(Theme.Typography.sectionTitle)
                    .monospacedDigit()
                    .foregroundStyle(Theme.primaryText)
                Spacer()
                SettingsButton(title: "Stop", tint: Theme.danger) { controller.stop() }
            } else if controller.phase == .saving {
                ProgressView()
                    .controlSize(.small)
                Text("Saving recording…")
                    .font(Theme.Typography.sectionTitle)
                    .foregroundStyle(Theme.primaryText)
                Spacer()
            } else {
                SettingsButton(title: "Record Screen…") { onRecord(.screen) }
                SettingsButton(title: "Record Window…") { onRecord(.window) }
                Spacer()
                Toggle("Voice", isOn: $controller.recordsVoice)
                Toggle("Cursor", isOn: $controller.showsCursor)
                Toggle("Clicks", isOn: $controller.showsClicks)
            }
        }
        .toggleStyle(.checkbox)
        .font(Theme.Typography.pillLabel)
        .foregroundStyle(Theme.primaryText)
        .disabled(controller.phase == .starting || controller.phase == .saving)
        .frame(height: 32)
    }
}
