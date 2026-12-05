import AppKit
import SwiftUI
import XCTest
@testable import NotchActivityBar

/// Text on the panel must stay readable over the least favourable window behind
/// it: white behind the dark panel, black behind the light one.
@MainActor
final class ThemeContrastTests: XCTestCase {
    func testPanelTextContrast() throws {
        for (name, backdrop) in [(NSAppearance.Name.darkAqua, 1.0), (.aqua, 0.0)] {
            let appearance = try XCTUnwrap(NSAppearance(named: name))
            appearance.performAsCurrentDrawingAppearance {
                let panel = blend(Theme.glassWash, over: [backdrop, backdrop, backdrop])
                let minimums: [(Color, Double)] = [
                    (Theme.primaryText, 7),
                    (Theme.secondaryText, 4.5),
                    (Theme.inactiveTabText, 4.5),
                    (Theme.tertiaryText, 3.5),
                    (Theme.inactiveTabCountText, 3.5),
                ]
                for (color, minimum) in minimums {
                    let ratio = contrast(blend(color, over: panel), panel)
                    XCTAssertGreaterThanOrEqual(ratio, minimum, "\(name.rawValue) \(color)")
                }
            }
        }
    }

    private func blend(_ color: Color, over base: [Double]) -> [Double] {
        guard let c = NSColor(color).usingColorSpace(.sRGB) else { return base }
        let alpha = Double(c.alphaComponent)
        return zip([c.redComponent, c.greenComponent, c.blueComponent], base)
            .map { Double($0) * alpha + $1 * (1 - alpha) }
    }

    private func contrast(_ a: [Double], _ b: [Double]) -> Double {
        func luminance(_ rgb: [Double]) -> Double {
            let linear = rgb.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
            return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
        }
        let values = [luminance(a), luminance(b)].sorted()
        return (values[1] + 0.05) / (values[0] + 0.05)
    }
}
