import AppKit
import SwiftUI

struct TranscriptionSettingsPane: View {
    @Bindable var aiSettings: MeetingAISettings
    let apiKeyStore: GeminiAPIKeyStore

    @State private var keyInput = ""
    @State private var showSavedConfirmation = false
    @FocusState private var isKeyFieldFocused: Bool

    var body: some View {
        SettingsGroup(
            title: "Meeting Transcription",
            footnote: "Apple Speech runs on-device with no key, but doesn't support every language. Gemini Live covers more (e.g. Lithuanian) and needs an API key."
        ) {
            SettingsRow(title: "Engine") {
                GlassDropdownPicker(
                    title: aiSettings.engine.label,
                    selection: $aiSettings.engine,
                    options: TranscriptionEngine.allCases.map {
                        GlassDropdownPicker<TranscriptionEngine, Text>.Option(id: $0, title: $0.label)
                    }
                )
                .frame(width: Theme.settingsControlWidth)
            }
            SettingsDivider()
            SettingsRow(
                title: "Language",
                subtitle: MeetingLanguageCatalog.isSupported(aiSettings.languageCode, by: aiSettings.engine)
                    ? nil
                    : "This engine can't transcribe it — switch to Gemini Live."
            ) {
                GlassDropdownPicker(
                    title: MeetingLanguageCatalog.displayName(for: aiSettings.languageCode),
                    selection: $aiSettings.languageCode,
                    options: MeetingLanguageCatalog.available(for: aiSettings.engine).map {
                        GlassDropdownPicker<String, Text>.Option(id: $0.code, title: $0.displayName)
                    }
                )
                .frame(width: Theme.settingsControlWidth)
            }
            SettingsDivider()
            SettingsToggleRow(
                title: "AI summary after each meeting",
                subtitle: "Uses the Gemini API key. Needs network access after recording stops.",
                isOn: $aiSettings.isSummaryEnabled
            )
        }

        apiKeyGroup
    }

    private var apiKeyGroup: some View {
        SettingsGroup(title: "Gemini API Key", footnote: "Stored securely in the Keychain.") {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                SecureField("Gemini API key", text: $keyInput, prompt: Theme.prompt("AIza..."))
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

                    SettingsButton(title: "Save", action: saveKey)
                        .disabled(keyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    if apiKeyStore.hasKey {
                        SettingsButton(title: "Remove", tint: Theme.danger, action: clearKey)
                    }
                }

                Label(statusText, systemImage: statusIcon)
                    .font(Theme.Typography.sectionSubtitle)
                    .foregroundStyle(statusColor)
            }
            .padding(.vertical, 12)
            SettingsDivider()
            SettingsRow(title: "Need a key?") {
                SettingsButton(title: "Open aistudio.google.com") {
                    if let url = URL(string: "https://aistudio.google.com/apikey") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
        }
    }

    private var statusIcon: String {
        if showSavedConfirmation { return "checkmark.circle.fill" }
        return apiKeyStore.hasKey ? "checkmark.circle.fill" : "exclamationmark.circle"
    }

    private var statusColor: Color {
        if showSavedConfirmation { return Theme.success }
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
