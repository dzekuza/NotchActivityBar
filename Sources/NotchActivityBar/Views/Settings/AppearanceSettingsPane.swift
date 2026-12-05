import SwiftUI

struct AppearanceSettingsPane: View {
    @Bindable var notchState: NotchViewState

    var body: some View {
        SettingsGroup(title: "Panel") {
            SettingsRow(title: "Background", subtitle: "The closed notch always stays black.") {
                PillSegmentPicker(options: PanelAppearance.allCases, selection: $notchState.appearance, label: \.label)
            }
        }

        SettingsGroup(title: "Closed Notch") {
            SettingsRow(title: "Size", subtitle: "Size of the bar at the top of the screen.") {
                PillSegmentPicker(options: NotchSize.allCases, selection: $notchState.notchSize, label: \.label)
            }
            SettingsDivider()
            SettingsToggleRow(
                title: "Eyes companion",
                subtitle: "Glowing eyes that follow your pointer, blink, and react to recordings and agents.",
                isOn: $notchState.showCompanion
            )
        }
    }
}
