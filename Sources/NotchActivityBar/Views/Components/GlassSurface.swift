import SwiftUI

/// Backs a view with native Liquid Glass on macOS 26 and later, an imitation
/// (`fallback` plus a drawn rim) on older systems, and a solid fill whenever
/// Reduce Transparency is on.
private struct GlassSurface<S: Shape, Outline: ShapeStyle, Fallback: View>: ViewModifier {
    let shape: S
    let outline: Outline
    @ViewBuilder let fallback: () -> Fallback

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background { shape.fill(Theme.panelBackground) }
                .overlay { rim }
        } else if #available(macOS 26.0, *) {
            // Native glass draws its own rim. The later background sits further
            // back, so the wash lies on the glass and under the content.
            content
                .background { shape.fill(Theme.glassWash) }
                .background { Color.clear.glassEffect(.regular, in: shape) }
        } else {
            content
                .background { fallback().clipShape(shape) }
                .overlay { rim }
        }
    }

    private var rim: some View {
        shape.stroke(outline, lineWidth: 1).allowsHitTesting(false)
    }
}

extension View {
    func glassSurface(
        in shape: some Shape,
        outline: some ShapeStyle,
        @ViewBuilder fallback: @escaping () -> some View
    ) -> some View {
        modifier(GlassSurface(shape: shape, outline: outline, fallback: fallback))
    }

    /// The small pills that hang under the notch.
    func glassPill() -> some View {
        glassSurface(in: Capsule(), outline: Theme.panelBorder) {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(Theme.panelTranslucentTint)
        }
    }
}
