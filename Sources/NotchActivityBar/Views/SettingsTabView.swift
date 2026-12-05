import AppKit
import CoreAudio
import SwiftUI

struct SettingsTabView: View {
    let aiSettings: MeetingAISettings
    let apiKeyStore: GeminiAPIKeyStore
    let permissions: PermissionsController
    let compressionSettings: ImageCompressionSettings
    let notchState: NotchViewState
    let onCheckForUpdates: () -> Void

    @State private var deviceManager = AudioDeviceManager.shared
    @State private var keyInput = ""
    @State private var showSavedConfirmation = false
    @FocusState private var isKeyFieldFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                notchSizeSection
                Divider()
                companionSection
                Divider()
                permissionsSection
                Divider()
                microphoneSection
                Divider()
                transcriptionSection
                Divider()
                summarySection
                Divider()
                apiKeySection
                Divider()
                imageCompressionSection
                Divider()
                updateSection
            }
            .padding(.horizontal, 28)
            .padding(.top, 8)
            .padding(.bottom, 20)
            .frame(width: Theme.expandedWidth, alignment: .leading)
        }
        .frame(width: Theme.expandedWidth, height: Theme.expandedContentMaxHeight)
        .onAppear { permissions.refresh() }
    }

    // MARK: - Sections

    private var notchSizeSection: some View {
        SettingsSection(
            title: "Notch Size",
            subtitle: "Size of the collapsed notch bar at the top of the screen."
        ) {
            HStack(spacing: 6) {
                ForEach(NotchSize.allCases) { size in
                    let isSelected = notchState.notchSize == size
                    Button {
                        notchState.notchSize = size
                    } label: {
                        Text(size.label)
                            .font(Theme.Typography.pillLabel)
                            .foregroundStyle(isSelected ? Theme.activeTabText : Theme.inactiveTabText)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                Capsule().fill(isSelected ? Theme.activeTabBackground : Theme.inactiveTabBackground)
                            )
                    }
                    .buttonStyle(PillButtonStyle())
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
    }

    private var companionSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle(isOn: Bindable(notchState).showCompanion) {
                Text("Show Notchy companion in the notch")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.primaryText)
            }
            .toggleStyle(.switch)
            .controlSize(.small)
            Text("A small character that walks inside the idle notch and reacts to your pointer, recordings, and agents.")
                .font(Theme.Typography.sectionSubtitle)
                .foregroundStyle(Theme.secondaryText)
        }
    }

    private var microphoneSection: some View {
        SettingsSection(
            title: "Microphone Input Device",
            subtitle: "Select which microphone input to use for call and meeting audio capture."
        ) {
            HStack(spacing: 8) {
                let selectedDeviceID = deviceManager.selectedDeviceID ?? 0
                let selectedDeviceTitle = selectedDeviceID == 0
                    ? "System Default Input"
                    : (deviceManager.availableDevices.first { $0.id == selectedDeviceID }?.name ?? "System Default Input")
                let deviceOptions = [GlassDropdownPicker<AudioDeviceID, Text>.Option(id: 0, title: "System Default Input")]
                    + deviceManager.availableDevices.map {
                        GlassDropdownPicker<AudioDeviceID, Text>.Option(id: $0.id, title: $0.name)
                    }

                GlassDropdownPicker(
                    title: selectedDeviceTitle,
                    selection: Binding(
                        get: { deviceManager.selectedDeviceID ?? 0 },
                        set: { newID in deviceManager.selectedDeviceID = (newID == 0 ? nil : newID) }
                    ),
                    options: deviceOptions
                )

                Button {
                    deviceManager.refreshDevices()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.secondaryText)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(Theme.inactiveTabBackground))
                }
                .buttonStyle(IconCircleButtonStyle())
                .help("Refresh connected audio input devices")
                .accessibilityLabel("Refresh connected audio input devices")
            }
        }
    }

    private var transcriptionSection: some View {
        SettingsSection(
            title: "Meeting Transcription",
            subtitle: "Apple Speech transcribes fully on-device with no key needed, but doesn't support every language. Gemini Live covers more languages (e.g. Lithuanian) and also enables AI meeting summaries — both need an API key below."
        ) {
            GlassDropdownPicker(
                title: aiSettings.engine.label,
                selection: Binding(
                    get: { aiSettings.engine },
                    set: { aiSettings.engine = $0 }
                ),
                options: TranscriptionEngine.allCases.map {
                    GlassDropdownPicker<TranscriptionEngine, Text>.Option(id: $0, title: $0.label)
                }
            )

            HStack(spacing: 8) {
                Text("Language")
                    .font(Theme.Typography.sectionSubtitle)
                    .foregroundStyle(Theme.secondaryText)

                GlassDropdownPicker(
                    title: MeetingLanguageCatalog.displayName(for: aiSettings.languageCode),
                    selection: Binding(
                        get: { aiSettings.languageCode },
                        set: { aiSettings.languageCode = $0 }
                    ),
                    options: MeetingLanguageCatalog.available(for: aiSettings.engine).map {
                        GlassDropdownPicker<String, Text>.Option(id: $0.code, title: $0.displayName)
                    }
                )
                .frame(maxWidth: 240)
            }

            if !MeetingLanguageCatalog.isSupported(aiSettings.languageCode, by: aiSettings.engine) {
                Text("Apple Speech can't transcribe \(MeetingLanguageCatalog.displayName(for: aiSettings.languageCode)) — switch to Gemini Live for this language.")
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.amber)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var summarySection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle(isOn: Binding(
                get: { aiSettings.isSummaryEnabled },
                set: { aiSettings.isSummaryEnabled = $0 }
            )) {
                Text("Generate AI summary after each meeting")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.primaryText)
            }
            .toggleStyle(.switch)
            .controlSize(.small)
            Text("Uses the Gemini API key below. Requires network access after recording stops.")
                .font(Theme.Typography.sectionSubtitle)
                .foregroundStyle(Theme.secondaryText)
        }
    }

    private var apiKeySection: some View {
        SettingsSection(
            title: "Gemini API Key",
            subtitle: "Used for Gemini Live transcription and AI meeting summaries. Stored securely in the Keychain.",
            spacing: 8
        ) {
            HStack(spacing: 8) {
                SecureField("AIza...", text: $keyInput)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.primaryText)
                    .focused($isKeyFieldFocused)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.rowCornerRadius, style: .continuous)
                            .fill(Theme.cardBackground)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: Theme.rowCornerRadius, style: .continuous)
                            .strokeBorder(isKeyFieldFocused ? Theme.cardBorderHover : Theme.cardBorderDefault, lineWidth: 1)
                    }
                    .frame(maxWidth: 320)
                    .onSubmit(saveKey)

                Button(action: saveKey) {
                    Text("Save")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.activeTabText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Theme.activeTabBackground))
                }
                .buttonStyle(PillButtonStyle())
                .disabled(keyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                if apiKeyStore.hasKey {
                    Button(action: clearKey) {
                        Text("Remove")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.danger)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Theme.danger.opacity(0.15)))
                    }
                    .buttonStyle(PillButtonStyle())
                }
            }

            HStack(spacing: 6) {
                Image(systemName: statusIcon)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(statusColor)
                Text(statusText)
                    .font(Theme.Typography.sectionSubtitle)
                    .foregroundStyle(statusColor)

                Spacer(minLength: 12)

                Button {
                    if let url = URL(string: "https://aistudio.google.com/apikey") {
                        NSWorkspace.shared.open(url)
                    }
                } label: {
                    Text("Get a key at aistudio.google.com")
                        .font(Theme.Typography.sectionSubtitle)
                        .foregroundStyle(Theme.secondaryText)
                        .underline()
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var imageCompressionSection: some View {
        SettingsSection(
            title: "Image Compression",
            subtitle: "Choose the output format for each source image type when compressing in the Compress tab.",
            spacing: 8
        ) {
            formatMappingRow(label: "From JPG / JPEG", selection: Bindable(compressionSettings).fromJPEG)
            formatMappingRow(label: "From PNG", selection: Bindable(compressionSettings).fromPNG)
            formatMappingRow(label: "From Other", selection: Bindable(compressionSettings).fromOther)
        }
    }

    private func formatMappingRow(label: String, selection: Binding<CompressionOutputFormat>) -> some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.primaryText)
                .frame(width: 120, alignment: .leading)

            GlassDropdownPicker(
                title: selection.wrappedValue.label,
                selection: selection,
                options: CompressionOutputFormat.allCases.map {
                    GlassDropdownPicker<CompressionOutputFormat, Text>.Option(id: $0, title: $0.label)
                }
            )
            .frame(maxWidth: 280)
        }
    }

    private var updateSection: some View {
        SettingsSection(title: "Software Update") {
            Button(action: onCheckForUpdates) {
                Text("Check for Updates…")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.primaryText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Theme.inactiveTabBackground))
            }
            .buttonStyle(PillButtonStyle())
        }
    }

    // MARK: - Permissions

    private var permissionsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("Recording Permissions")
                    .font(Theme.Typography.sectionTitle)
                    .foregroundStyle(Theme.primaryText)

                Spacer()

                Button {
                    permissions.refresh()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.secondaryText)
                }
                .buttonStyle(IconCircleButtonStyle())
                .help("Re-check permissions")
                .accessibilityLabel("Re-check recording permissions")
            }

            Text("Recording a meeting needs the first three. macOS doesn't notify apps when you change these, so re-check after editing them in System Settings.")
                .font(Theme.Typography.sectionSubtitle)
                .foregroundStyle(Theme.secondaryText)

            ForEach(PermissionsController.Kind.allCases) { kind in
                permissionRow(kind)
            }

            Text("macOS asks only once per permission and remembers the answer forever after — if no prompt appears when you record, a decision is already stored. Reset clears it so the system asks again; the app may need a relaunch afterwards.")
                .font(Theme.Typography.sectionSubtitle)
                .foregroundStyle(Theme.tertiaryText)

            if let resetFailure = permissions.resetFailure {
                Text(resetFailure)
                    .font(Theme.Typography.sectionSubtitle)
                    .foregroundStyle(Theme.danger)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if permissions.screenRecordingNeedsRelaunch {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.amber)
                    Text("Screen Recording was granted after launch — macOS only applies it to a freshly started app.")
                        .font(Theme.Typography.sectionSubtitle)
                        .foregroundStyle(Theme.amber)

                    Spacer(minLength: 8)

                    Button(action: relaunch) {
                        Text("Relaunch")
                            .font(Theme.Typography.pillLabel)
                            .foregroundStyle(Theme.activeTabText)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Theme.activeTabBackground))
                    }
                    .buttonStyle(PillButtonStyle())
                }
            }
        }
    }

    private func permissionRow(_ kind: PermissionsController.Kind) -> some View {
        let status = permissions.status(for: kind)
        return HStack(spacing: 8) {
            Image(systemName: status.isGranted ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(status.isGranted ? Color.green : Theme.amber)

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
        .padding(.vertical, 2)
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
                    NSLog("SettingsTabView: relaunch failed — \(failure)")
                    return
                }
                NSApp.terminate(nil)
            }
        }
    }

    private var statusIcon: String {
        if showSavedConfirmation { return "checkmark.circle.fill" }
        return apiKeyStore.hasKey ? "checkmark.circle.fill" : "exclamationmark.circle"
    }

    private var statusColor: Color {
        if showSavedConfirmation { return .green }
        return apiKeyStore.hasKey ? Theme.secondaryText : Theme.amber
    }

    private var statusText: String {
        if showSavedConfirmation { return "Key saved" }
        return apiKeyStore.hasKey ? "A key is configured" : "No key configured — Gemini Live and AI summaries are disabled"
    }

    private func saveKey() {
        let trimmed = keyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        apiKeyStore.setKey(trimmed)
        keyInput = ""
        showSavedConfirmation = true
        Task {
            try? await Task.sleep(for: .seconds(2))
            showSavedConfirmation = false
        }
    }

    private func clearKey() {
        apiKeyStore.clearKey()
        showSavedConfirmation = false
    }
}

private struct SettingsSection<Content: View>: View {
    let title: String
    var subtitle: String?
    var spacing: CGFloat = 5
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            Text(title)
                .font(Theme.Typography.sectionTitle)
                .foregroundStyle(Theme.primaryText)
            if let subtitle {
                Text(subtitle)
                    .font(Theme.Typography.sectionSubtitle)
                    .foregroundStyle(Theme.secondaryText)
            }
            content()
        }
    }
}
