import AppKit

/// User-selectable size of the idle notch pill.
enum NotchSize: Double, CaseIterable, Identifiable {
    case regular = 1.0
    case large = 1.5
    case extraLarge = 2.0

    var id: Double { rawValue }
    var scale: CGFloat { CGFloat(rawValue) }
    var label: String { "\(Int(rawValue * 100))%" }
}

struct NotchGeometry {
    let width: CGFloat
    let height: CGFloat
    let hasPhysicalNotch: Bool
    /// Height of the strip the camera housing hides, independent of the chosen
    /// notch size. Zero on displays without a notch.
    var cameraInset: CGFloat = 0

    static func resolve(for screen: NSScreen, size: NotchSize, showsCompanion: Bool) -> NotchGeometry {
        let topInset = screen.safeAreaInsets.top

        guard topInset > 0,
              let leftArea = screen.auxiliaryTopLeftArea,
              let rightArea = screen.auxiliaryTopRightArea
        else {
            return NotchGeometry(
                width: Theme.idleWidth * size.scale,
                height: Theme.fallbackMenuBarHeight * size.scale,
                hasPhysicalNotch: false
            )
        }

        let notchWidth = screen.frame.width - leftArea.width - rightArea.width
        return NotchGeometry(
            width: max(notchWidth, Theme.idleWidth) * size.scale,
            // The eyes would be invisible behind the camera, so they get their
            // own strip underneath it.
            height: showsCompanion
                ? topInset + Theme.companionHeight * size.scale
                : topInset * size.scale,
            hasPhysicalNotch: true,
            cameraInset: topInset
        )
    }
}
