import AppKit
import SwiftUI

/// Owns the standalone settings window.
@MainActor
final class SettingsWindowController {
    private var window: NSWindow?

    var appearance: NSAppearance? {
        didSet { window?.appearance = appearance }
    }

    func show(content: (_ onClose: @escaping () -> Void) -> SettingsView) {
        let window = window ?? makeWindow(content: content)
        self.window = window
        // An accessory app has to activate itself or the window opens behind
        // whatever is frontmost and can't take typing.
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow(content: (_ onClose: @escaping () -> Void) -> SettingsView) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Theme.settingsWindowSize),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "Settings"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        // The view draws its own close button.
        for button: NSWindow.ButtonType in [.closeButton, .miniaturizeButton, .zoomButton] {
            window.standardWindowButton(button)?.isHidden = true
        }
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.moveToActiveSpace]
        window.appearance = appearance
        let hostingView = NSHostingView(rootView: content { [weak window] in window?.close() })
        // The content runs under the transparent title bar; honouring its safe
        // area would grow the window and leave an empty strip.
        hostingView.safeAreaRegions = []
        window.contentView = hostingView
        window.center()
        return window
    }
}
