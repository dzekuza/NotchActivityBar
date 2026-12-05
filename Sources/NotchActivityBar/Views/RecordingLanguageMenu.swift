import SwiftUI

/// Language switch inside the closed notch's recording row.
struct RecordingLanguageMenu: View {
    let language: RecordingLanguage
    let onSelect: (String) -> Void

    var body: some View {
        Menu {
            ForEach(language.languages) { option in
                Toggle(option.displayName, isOn: Binding(
                    get: { option.code == language.selectedCode },
                    set: { _ in onSelect(option.code) }
                ))
            }
        } label: {
            HStack(spacing: 4) {
                if !language.engineSupportsSelection {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(Theme.amber)
                }
                Text(language.shortLabel)
                Image(systemName: "chevron.down")
                    .font(.system(size: 8, weight: .bold))
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Theme.onMedia)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(Theme.onNotchChipBackground))
        }
        .menuStyle(.button)
        .buttonStyle(PillButtonStyle())
        .menuIndicator(.hidden)
        .fixedSize()
        .help(
            language.engineSupportsSelection
                ? "Transcription language"
                : "Apple Speech can't transcribe this language — switch to Gemini Live in Settings."
        )
        .accessibilityLabel("Transcription language: \(language.shortLabel)")
    }
}
