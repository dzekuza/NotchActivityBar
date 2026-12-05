import AppKit
import CoreAudio
import SwiftUI

struct RecordingSettingsPane: View {
    let permissions: PermissionsController

    @State private var deviceManager = AudioDeviceManager.shared

    var body: some View {
        SettingsGroup(title: "Microphone") {
            SettingsRow(title: "Input device", subtitle: "Used for call and meeting audio capture.") {
                microphonePicker
            }
        }

        SettingsGroup(
            title: "Permissions",
            footnote: "Recording a meeting needs the first three. macOS asks only once per permission; Reset clears the stored answer so it asks again, and the app may need a relaunch afterwards."
        ) {
            ForEach(PermissionsController.Kind.allCases) { kind in
                permissionRow(kind)
                SettingsDivider()
            }
            SettingsRow(title: "Re-check permissions", subtitle: "macOS doesn't notify apps when you change them.") {
                SettingsButton(title: "Re-check") { permissions.refresh() }
            }
        }

        if let resetFailure = permissions.resetFailure {
            Text(resetFailure)
                .font(Theme.Typography.sectionSubtitle)
                .foregroundStyle(Theme.danger)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }

        if permissions.screenRecordingNeedsRelaunch {
            SettingsGroup {
                SettingsRow(
                    title: "Relaunch needed",
                    subtitle: "Screen Recording was granted after launch — macOS only applies it to a freshly started app."
                ) {
                    SettingsButton(title: "Relaunch", tint: Theme.amber, action: relaunch)
                }
            }
        }
    }

    private var microphonePicker: some View {
        HStack(spacing: 8) {
            let selectedID = deviceManager.selectedDeviceID ?? 0
            let options = [GlassDropdownPicker<AudioDeviceID, Text>.Option(id: 0, title: "System Default Input")]
                + deviceManager.availableDevices.map {
                    GlassDropdownPicker<AudioDeviceID, Text>.Option(id: $0.id, title: $0.name)
                }

            GlassDropdownPicker(
                title: options.first { $0.id == selectedID }?.title ?? "System Default Input",
                selection: Binding(
                    get: { deviceManager.selectedDeviceID ?? 0 },
                    set: { deviceManager.selectedDeviceID = ($0 == 0 ? nil : $0) }
                ),
                options: options
            )
            .frame(width: Theme.settingsControlWidth)

            Button("Refresh audio input devices", systemImage: "arrow.clockwise") {
                deviceManager.refreshDevices()
            }
            .labelStyle(.iconOnly)
            .buttonStyle(IconCircleButtonStyle())
            .foregroundStyle(Theme.secondaryText)
            .help("Refresh connected audio input devices")
        }
    }

    private func permissionRow(_ kind: PermissionsController.Kind) -> some View {
        let status = permissions.status(for: kind)
        return HStack(spacing: 8) {
            Image(systemName: status.isGranted ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(status.isGranted ? Theme.success : Theme.amber)

            VStack(alignment: .leading, spacing: 1) {
                Text(kind.title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.primaryText)
                Text(kind.detail)
                    .font(Theme.Typography.sectionSubtitle)
                    .foregroundStyle(Theme.secondaryText)
            }

            Spacer(minLength: 12)

            if status.isGranted {
                Text("Allowed")
                    .font(Theme.Typography.sectionSubtitle)
                    .foregroundStyle(Theme.secondaryText)
            } else {
                Button {
                    permissions.request(kind)
                } label: {
                    Text(status == .notDetermined ? "Allow…" : "Open Settings…")
                        .font(Theme.Typography.pillLabel)
                        .foregroundStyle(Theme.primaryText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Theme.inactiveTabBackground))
                }
                .buttonStyle(PillButtonStyle())
                .accessibilityLabel("Grant \(kind.title) access")
            }

            Button {
                permissions.reset(kind)
            } label: {
                Text("Reset")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.secondaryText)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Theme.inactiveTabBackground.opacity(0.6)))
            }
            .buttonStyle(PillButtonStyle())
            .help("Clear the stored decision so macOS asks again")
            .accessibilityLabel("Reset \(kind.title) permission")
        }
        .padding(.vertical, 12)
    }

    /// Screen Recording grants only reach a process that was launched after the
    /// switch was flipped, so offer the same escape hatch macOS's own alert does.
    private func relaunch() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, error in
            let failure = error?.localizedDescription
            Task { @MainActor in
                if let failure {
                    NSLog("RecordingSettingsPane: relaunch failed — \(failure)")
                    return
                }
                NSApp.terminate(nil)
            }
        }
    }
}
