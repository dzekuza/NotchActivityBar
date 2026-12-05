import SwiftUI

struct GeneralSettingsPane: View {
    let onCheckForUpdates: () -> Void

    @State private var launchAtLogin = LoginItemManager.isEnabled

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }

    var body: some View {
        SettingsGroup {
            SettingsToggleRow(
                title: "Launch at login",
                subtitle: "Start Notch Activity Bar when you sign in.",
                isOn: $launchAtLogin
            )
            .onChange(of: launchAtLogin) { _, requested in
                let actual = LoginItemManager.setEnabled(requested)
                if actual != requested { launchAtLogin = actual }
            }
        }

        SettingsGroup(title: "Software Update") {
            SettingsRow(title: "Version \(version)", subtitle: "Updates are also checked automatically.") {
                SettingsButton(title: "Check for Updates…", action: onCheckForUpdates)
            }
        }
    }
}
