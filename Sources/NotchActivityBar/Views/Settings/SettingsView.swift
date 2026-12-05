import SwiftUI

/// Content of the settings window: a sidebar of panes beside the selected one.
struct SettingsView: View {
    let aiSettings: MeetingAISettings
    let apiKeyStore: GeminiAPIKeyStore
    let permissions: PermissionsController
    let compressionSettings: ImageCompressionSettings
    let notchState: NotchViewState
    let onCheckForUpdates: () -> Void
    let onClose: () -> Void

    @State private var selection: SettingsPane = .general

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Rectangle()
                .fill(Theme.divider)
                .frame(width: 1)
            detail
        }
        .frame(width: Theme.settingsWindowSize.width, height: Theme.settingsWindowSize.height)
        .background(Theme.windowBackground)
        .onAppear { permissions.refresh() }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Settings")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.secondaryText)
                .padding(.horizontal, 10)
                .padding(.bottom, 6)

            ForEach(SettingsPane.allCases) { pane in
                SettingsSidebarRow(pane: pane, isSelected: selection == pane) {
                    selection = pane
                }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .padding(.top, 8)
        .frame(width: Theme.settingsSidebarWidth)
        .background(Theme.windowSidebarBackground)
    }

    private var detail: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(selection.rawValue)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Theme.primaryText)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.secondaryText)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(Theme.inactiveTabBackground))
                }
                .buttonStyle(IconCircleButtonStyle())
                .keyboardShortcut(.cancelAction)
                .accessibilityLabel("Close settings")
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 18)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    paneContent
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            // A fresh scroll view per pane, so each opens at the top.
            .id(selection)
        }
    }

    @ViewBuilder
    private var paneContent: some View {
        switch selection {
        case .general:
            GeneralSettingsPane(onCheckForUpdates: onCheckForUpdates)
        case .appearance:
            AppearanceSettingsPane(notchState: notchState)
        case .recording:
            RecordingSettingsPane(permissions: permissions)
        case .transcription:
            TranscriptionSettingsPane(aiSettings: aiSettings, apiKeyStore: apiKeyStore)
        case .compression:
            CompressionSettingsPane(settings: compressionSettings)
        }
    }
}
