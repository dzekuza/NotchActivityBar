import SwiftUI

struct CompressionSettingsPane: View {
    @Bindable var settings: ImageCompressionSettings

    var body: some View {
        SettingsGroup(
            title: "Output Format",
            footnote: "Applies to images compressed in the Compress tab."
        ) {
            formatRow("From JPG / JPEG", selection: $settings.fromJPEG)
            SettingsDivider()
            formatRow("From PNG", selection: $settings.fromPNG)
            SettingsDivider()
            formatRow("From other formats", selection: $settings.fromOther)
        }
    }

    private func formatRow(_ title: String, selection: Binding<CompressionOutputFormat>) -> some View {
        SettingsRow(title: title) {
            GlassDropdownPicker(
                title: selection.wrappedValue.label,
                selection: selection,
                options: CompressionOutputFormat.allCases.map {
                    GlassDropdownPicker<CompressionOutputFormat, Text>.Option(id: $0, title: $0.label)
                }
            )
            .frame(width: Theme.settingsControlWidth)
        }
    }
}
