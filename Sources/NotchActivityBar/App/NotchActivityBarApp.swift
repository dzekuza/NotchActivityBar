import SwiftUI

@main
struct NotchActivityBarApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
        // Settings live in `SettingsWindowController`; without this, ⌘, would
        // open the empty scene above.
        .commands {
            CommandGroup(replacing: .appSettings) {}
        }
    }
}
