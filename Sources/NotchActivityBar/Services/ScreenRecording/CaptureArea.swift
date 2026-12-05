import AppKit
@preconcurrency import ScreenCaptureKit

/// Where on screen the recorded display or window currently is.
enum CaptureArea: Sendable {
    case display(CGDirectDisplayID)
    case window(CGWindowID)
    case fixed(CGRect)

    @available(macOS 15.0, *)
    init(filter: SCContentFilter) {
        if #available(macOS 15.2, *) {
            if filter.style == .window, let window = filter.includedWindows.first {
                self = .window(window.windowID)
                return
            }
            if let display = filter.includedDisplays.first {
                self = .display(display.displayID)
                return
            }
        }
        self = .fixed(filter.contentRect)
    }

    /// In AppKit screen coordinates. Read at each click, since windows move.
    @MainActor
    var frame: CGRect? {
        switch self {
        case .display(let id):
            return Self.appKitRect(CGDisplayBounds(id))
        case .window(let id):
            guard let info = (CGWindowListCopyWindowInfo(.optionIncludingWindow, id) as? [[String: Any]])?.first,
                  let dictionary = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: dictionary)
            else { return nil }
            return Self.appKitRect(bounds)
        case .fixed(let rect):
            return Self.appKitRect(rect)
        }
    }

    /// CoreGraphics measures down from the top of the primary display.
    @MainActor
    private static func appKitRect(_ rect: CGRect) -> CGRect {
        let primaryHeight = CGDisplayBounds(CGMainDisplayID()).height
        return CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
    }
}
