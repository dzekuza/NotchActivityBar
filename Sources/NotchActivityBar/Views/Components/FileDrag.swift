import AppKit

/// A file a card hands over when dragged out of the notch.
struct FileDrag {
    let url: URL
    /// Follows the pointer; the file's icon is used while this is `nil`.
    let preview: NSImage?
}
