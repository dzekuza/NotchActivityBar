import AppKit

/// Notes where and when the mouse is pressed during a recording.
@MainActor
final class ClickTracker {
    private let area: CaptureArea
    private var monitor: Any?
    private var presses: [(uptime: TimeInterval, point: CGPoint, area: CGRect)] = []

    init(area: CaptureArea) {
        self.area = area
    }

    func start() {
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            let uptime = event.timestamp
            let point = NSEvent.mouseLocation
            MainActor.assumeIsolated {
                guard let self, let frame = self.area.frame else { return }
                self.presses.append((uptime, point, frame))
            }
        }
    }

    /// `movieStart` is the system uptime of the movie's first frame.
    func stop(movieStart: TimeInterval) -> [RecordedClick] {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        return presses.compactMap {
            RecordedClick(at: $0.point, in: $0.area, time: $0.uptime - movieStart)
        }
    }
}
