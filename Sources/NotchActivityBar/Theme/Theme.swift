import SwiftUI
import AppKit

enum Theme {
    private static func adaptive(light: NSColor, dark: NSColor) -> Color {
        Color(NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        })
    }

    static let panelBackground = adaptive(
        light: NSColor(red: 0.973, green: 0.973, blue: 0.976, alpha: 1),
        dark: NSColor(red: 0.039, green: 0.039, blue: 0.043, alpha: 1)
    )
    /// Laid between native glass and content. Text contrast must not depend on
    /// whatever window happens to be behind the panel.
    static let glassWash = adaptive(
        light: NSColor(white: 0.97, alpha: 0.82),
        dark: NSColor(white: 0.07, alpha: 0.86)
    )
    static let placeholderText = tertiaryText
    static let success = adaptive(
        light: NSColor(red: 0.12, green: 0.58, blue: 0.36, alpha: 1),
        dark: NSColor(red: 0.298, green: 0.765, blue: 0.541, alpha: 1)
    )
    static let info = adaptive(
        light: NSColor(red: 0.10, green: 0.42, blue: 0.85, alpha: 1),
        dark: NSColor(red: 0.353, green: 0.635, blue: 1.0, alpha: 1)
    )

    // Content drawn on artwork, scrims and the recording gradient, which look
    // the same in light and dark mode.
    static let onMedia = Color.white
    static let mediaScrim = Color.black
    static let onMediaChipBackground = Color.black.opacity(0.28)
    static let onNotchChipBackground = Color.white.opacity(0.18)
    static let recordingGradient = [
        Color(red: 0.36, green: 0.34, blue: 1.0),
        Color(red: 0.68, green: 0.32, blue: 1.0),
        Color(red: 1.0, green: 0.36, blue: 0.66),
        Color(red: 1.0, green: 0.56, blue: 0.26),
    ]

    /// Black or white, whichever reads on an arbitrary colour swatch.
    static func text(on swatch: Color?) -> Color {
        guard let swatch, let rgb = NSColor(swatch).usingColorSpace(.sRGB) else { return primaryText }
        let brightness = 0.299 * rgb.redComponent + 0.587 * rgb.greenComponent + 0.114 * rgb.blueComponent
        return brightness > 0.6 ? .black : .white
    }

    // Settings window surfaces.
    static let windowBackground = adaptive(
        light: NSColor(white: 1.0, alpha: 1),
        dark: NSColor(white: 0.11, alpha: 1)
    )
    static let windowSidebarBackground = adaptive(
        light: NSColor(white: 0.965, alpha: 1),
        dark: NSColor(white: 0.085, alpha: 1)
    )
    static let windowGroupBackground = adaptive(
        light: NSColor(white: 0.965, alpha: 1),
        dark: NSColor(white: 0.155, alpha: 1)
    )
    static let settingsWindowSize = CGSize(width: 780, height: 560)
    static let settingsSidebarWidth: CGFloat = 210
    static let settingsControlWidth: CGFloat = 230

    /// Placeholder for text fields; the system's own is unreadable on the panel.
    static func prompt(_ text: String) -> Text {
        Text(text).foregroundStyle(placeholderText)
    }

    /// Tint and rim colors for the glass imitation used before macOS 26.
    static let panelTranslucentTint = adaptive(
        light: NSColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.28),
        dark: NSColor(red: 0.06, green: 0.06, blue: 0.08, alpha: 0.38)
    )
    /// Specular glass rim highlight so the panel silhouette catches light like
    /// macOS / iOS Liquid Glass.
    static let panelGlassHighlightTop = adaptive(
        light: NSColor.white.withAlphaComponent(0.65),
        dark: NSColor.white.withAlphaComponent(0.26)
    )
    static let panelGlassHighlightBottom = adaptive(
        light: NSColor.black.withAlphaComponent(0.10),
        dark: NSColor.white.withAlphaComponent(0.07)
    )
    static let panelBorder = adaptive(
        light: NSColor.black.withAlphaComponent(0.08),
        dark: NSColor.white.withAlphaComponent(0.12)
    )
    static let amber = adaptive(
        light: NSColor(red: 0.80, green: 0.52, blue: 0.0, alpha: 1),
        dark: NSColor(red: 1.0, green: 0.690, blue: 0.125, alpha: 1)
    )
    static let danger = adaptive(
        light: NSColor(red: 0.86, green: 0.20, blue: 0.20, alpha: 1),
        dark: NSColor(red: 1.0, green: 0.318, blue: 0.318, alpha: 1)
    )
    static let primaryText = adaptive(
        light: NSColor(red: 0.09, green: 0.09, blue: 0.10, alpha: 1),
        dark: NSColor(red: 0.961, green: 0.961, blue: 0.941, alpha: 1)
    )
    static let secondaryText = adaptive(
        light: NSColor.black.withAlphaComponent(0.70),
        dark: NSColor.white.withAlphaComponent(0.80)
    )
    static let tertiaryText = adaptive(
        light: NSColor.black.withAlphaComponent(0.58),
        dark: NSColor.white.withAlphaComponent(0.62)
    )
    static let divider = adaptive(
        light: NSColor.black.withAlphaComponent(0.12),
        dark: NSColor.white.withAlphaComponent(0.14)
    )
    static let rowHover = adaptive(
        light: NSColor.black.withAlphaComponent(0.07),
        dark: NSColor.white.withAlphaComponent(0.10)
    )

    static let cardBackground = adaptive(
        light: NSColor.black.withAlphaComponent(0.05),
        dark: NSColor.white.withAlphaComponent(0.09)
    )
    static let activeTabBackground = adaptive(
        light: NSColor(red: 0.09, green: 0.09, blue: 0.10, alpha: 1),
        dark: NSColor(red: 0.961, green: 0.961, blue: 0.941, alpha: 1)
    )
    static let activeTabText = adaptive(
        light: NSColor(red: 0.98, green: 0.98, blue: 0.96, alpha: 1),
        dark: NSColor(red: 0.05, green: 0.05, blue: 0.06, alpha: 1)
    )
    static let inactiveTabBackground = adaptive(
        light: NSColor.black.withAlphaComponent(0.08),
        dark: NSColor.white.withAlphaComponent(0.13)
    )
    static let inactiveTabText = adaptive(
        light: NSColor.black.withAlphaComponent(0.72),
        dark: NSColor.white.withAlphaComponent(0.84)
    )
    static let inactiveTabCountText = adaptive(
        light: NSColor.black.withAlphaComponent(0.58),
        dark: NSColor.white.withAlphaComponent(0.62)
    )

    // Hairline border drawn around cards; brightens on hover.
    static let cardBorderDefault = adaptive(
        light: NSColor.black.withAlphaComponent(0.12),
        dark: NSColor.white.withAlphaComponent(0.16)
    )
    static let cardBorderHover = adaptive(
        light: NSColor.black.withAlphaComponent(0.24),
        dark: NSColor.white.withAlphaComponent(0.30)
    )

    // Small circular buttons (delete/expand) overlaid on card artwork —
    // stays a fixed dark chip in both modes since it sits on thumbnail
    // content rather than the panel background.
    static let overlayChipBackground = Color.black.opacity(0.65)

    // Subtle button chip background used inside modals (not on artwork).
    static let overlayButtonBackground = adaptive(
        light: NSColor.black.withAlphaComponent(0.08),
        dark: NSColor.white.withAlphaComponent(0.12)
    )

    // Full-panel dimming behind a modal overlay.
    static let modalScrim = Color.black.opacity(0.55)

    static let panelCornerRadius: CGFloat = 40
    /// The opened panel's outward flare where it meets the top of the screen.
    static let expandedTopCornerRadius: CGFloat = 20
    /// Clearance so bottom content stays out of the rounded corners.
    static let expandedBottomPadding: CGFloat = 8
    static let notchTopCornerRadius: CGFloat = 9
    static let rowCornerRadius: CGFloat = 12
    static let iconSlotCornerRadius: CGFloat = 8
    static let cardCornerRadius: CGFloat = 16

    static let idleWidth: CGFloat = 200
    static let idleHeight: CGFloat = 34
    /// Height of the strip the companion eyes live in at 100% notch size.
    static let companionHeight: CGFloat = 24
    /// The closed notch is solid black, like the camera housing it extends.
    static let idleNotchBackground = Color.black

    enum Eyes {
        static let fill = Color.white
        static let width: CGFloat = 9
        static let height: CGFloat = 13
        static let spacing: CGFloat = 14
        static let gazeRange = CGSize(width: 12, height: 4)
        /// Pointer distance at which the eyes are about three quarters turned.
        static let gazeFalloff: CGFloat = 300
        static let innerGlow = Color(red: 0.47, green: 0.75, blue: 1.0).opacity(0.75)
        static let outerGlow = Color(red: 0.31, green: 0.55, blue: 1.0).opacity(0.45)
    }
    static let toastExtraHeight: CGFloat = 32
    static let toastGap: CGFloat = 6
    static let toastPillHeight: CGFloat = 30
    static let recordingStripHeight: CGFloat = 30

    /// The language prompt needs a menu and a button side by side, so it is
    /// both taller than a toast and wider than the notch it hangs under.
    /// Wide enough for a few seconds of speech to be readable as it scrolls.
    static let recordingPillWidth: CGFloat = 340

    static let languagePillHeight: CGFloat = 34
    static let languagePromptWidth: CGFloat = 360
    static let toastDuration: Double = 1.8
    static let fallbackMenuBarHeight: CGFloat = 24
    static let expandedWidth: CGFloat = 680
    /// Content width plus the top flares on both sides.
    static let expandedOuterWidth: CGFloat = expandedWidth + expandedTopCornerRadius * 2
    static let expandedMaxHeight: CGFloat = 496
    /// Height budget for a tab's own content: `expandedMaxHeight` minus the
    /// search bar (60), the tab pill bar (~48), and enough room for the live
    /// recording banner (~46) that appears above the content on every tab but
    /// Meetings. A tab whose content can grow without bound must scroll within
    /// this — otherwise the panel clamps at `expandedMaxHeight` and silently
    /// clips whatever didn't fit, with no scrollbar to reveal it.
    static let expandedContentMaxHeight: CGFloat = 320
    static let cardWidth: CGFloat = 150
    static let cardImageHeight: CGFloat = 130
    static let cardShelfHeight: CGFloat = cardImageHeight + 60

    enum Motion {
        /// Critically damped default spring (Apple HIG: damping 1.0, response 0.35s).
        static func springDefault(reduceMotion: Bool) -> Animation? {
            reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 1.0)
        }

        /// Snappy spring for list insertions, modals, and quick transitions.
        static func springSnappy(reduceMotion: Bool) -> Animation? {
            reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.92)
        }

        /// Immediate micro-interaction spring for press-down and hover states.
        static func springInteractive(reduceMotion: Bool) -> Animation? {
            reduceMotion ? nil : .spring(response: 0.18, dampingFraction: 0.85)
        }
    }

    enum Typography {
        static let cardBody: Font = .system(size: 13, weight: .bold)
        static let cardTitle: Font = .system(size: 11, weight: .medium)
        static let cardMeta: Font = .system(size: 10, design: .monospaced)
        static let sectionTitle: Font = .system(size: 13, weight: .semibold)
        static let sectionSubtitle: Font = .system(size: 11)
        static let pillLabel: Font = .system(size: 11, weight: .semibold)
        static let modalBody: Font = .system(size: 13, weight: .medium)
    }
}
