import AppKit
import SwiftUI

/// Makes a card draggable as a real file, which chat apps, browsers and Finder
/// all accept. SwiftUI's `draggable(URL)` only offers a link, and the collapsing
/// panel takes its drag source with it.
struct FileDragArea: NSViewRepresentable {
    let file: FileDrag
    let onClick: () -> Void

    func makeNSView(context: Context) -> FileDragSourceView {
        FileDragSourceView(file: file, onClick: onClick)
    }

    func updateNSView(_ view: FileDragSourceView, context: Context) {
        view.file = file
        view.onClick = onClick
    }
}
