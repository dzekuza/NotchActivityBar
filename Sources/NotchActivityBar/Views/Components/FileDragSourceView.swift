import AppKit

final class FileDragSourceView: NSView, NSDraggingSource {
    var file: FileDrag
    var onClick: () -> Void

    /// Keeps the source alive if the panel collapses mid-drag.
    private static var dragging: FileDragSourceView?
    private static let dragThreshold: CGFloat = 4
    private var mouseDownLocation: NSPoint?

    init(file: FileDrag, onClick: @escaping () -> Void) {
        self.file = file
        self.onClick = onClick
        super.init(frame: .zero)
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // The notch panel is never key beforehand, so the first press must count.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    override func mouseDown(with event: NSEvent) {
        mouseDownLocation = event.locationInWindow
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = mouseDownLocation else { return }
        let location = event.locationInWindow
        guard hypot(location.x - start.x, location.y - start.y) >= Self.dragThreshold else { return }
        mouseDownLocation = nil

        let image = file.preview ?? NSWorkspace.shared.icon(forFile: file.url.path)
        let scale = min(Theme.cardWidth / max(image.size.width, 1), Theme.cardImageHeight / max(image.size.height, 1))
        let size = NSSize(width: image.size.width * scale, height: image.size.height * scale)
        let point = convert(location, from: nil)

        let item = NSDraggingItem(pasteboardWriter: file.url as NSURL)
        item.setDraggingFrame(
            NSRect(x: point.x - size.width / 2, y: point.y - size.height / 2, width: size.width, height: size.height),
            contents: image
        )
        Self.dragging = self
        beginDraggingSession(with: [item], event: event, source: self)
    }

    override func mouseUp(with event: NSEvent) {
        guard mouseDownLocation != nil else { return }
        mouseDownLocation = nil
        if bounds.contains(convert(event.locationInWindow, from: nil)) {
            onClick()
        }
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        // Copy only: dropping onto a folder must not move the original away.
        .copy
    }

    func draggingSession(_ session: NSDraggingSession, movedTo screenPoint: NSPoint) {
        // The panel hears nothing about our own drag, and has to get out of
        // the way once the file has left it.
        NotchPanelHold.onDragMoved?()
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        Self.dragging = nil
        NotchPanelHold.onDragMoved?()
    }
}
