import CoreGraphics
import Foundation

/// A mouse press made while recording, placed relative to what was captured so
/// it can be drawn at any video size.
struct RecordedClick: Sendable, Equatable {
    /// Seconds from the start of the movie.
    var time: TimeInterval
    /// 0...1 in both axes, origin at the bottom left.
    var position: CGPoint
    /// Width of the captured area in screen points.
    var captureWidth: CGFloat

    /// `nil` for a press outside the captured area. Both are in AppKit screen
    /// coordinates.
    init?(at point: CGPoint, in area: CGRect, time: TimeInterval) {
        guard area.width > 0, area.height > 0, area.contains(point), time >= 0 else { return nil }
        self.time = time
        position = CGPoint(x: (point.x - area.minX) / area.width, y: (point.y - area.minY) / area.height)
        captureWidth = area.width
    }
}
