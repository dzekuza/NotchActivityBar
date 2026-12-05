import SwiftUI

/// A rounded-rectangle-like shape whose top corners flare outward instead of
/// cutting inward, mimicking the curve where a MacBook's physical notch
/// blends into the flat menu bar. Bottom corners round normally (convex).
struct NotchShape: Shape {
    var topCornerRadius: CGFloat
    var bottomCornerRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topCornerRadius, bottomCornerRadius) }
        set {
            topCornerRadius = newValue.first
            bottomCornerRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let topRadius = min(topCornerRadius, rect.height, rect.width / 2)
        let bottomRadius = min(bottomCornerRadius, max(rect.height - topRadius, 0), rect.width / 2 - topRadius)

        // Distance of a cubic's control points from its ends for a near-circular arc.
        let k: CGFloat = 0.5523
        let top = topRadius * k
        let bottom = bottomRadius * k
        let left = rect.minX + topRadius
        let right = rect.maxX - topRadius

        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))

        // Top-left flare: hugs the top edge out to the corner, then curves
        // down into the left wall — the opposite of a normal cut corner.
        path.addCurve(
            to: CGPoint(x: left, y: rect.minY + topRadius),
            control1: CGPoint(x: rect.minX + top, y: rect.minY),
            control2: CGPoint(x: left, y: rect.minY + topRadius - top)
        )

        path.addLine(to: CGPoint(x: left, y: rect.maxY - bottomRadius))

        // Bottom-left convex rounded corner.
        path.addCurve(
            to: CGPoint(x: left + bottomRadius, y: rect.maxY),
            control1: CGPoint(x: left, y: rect.maxY - bottomRadius + bottom),
            control2: CGPoint(x: left + bottomRadius - bottom, y: rect.maxY)
        )

        path.addLine(to: CGPoint(x: right - bottomRadius, y: rect.maxY))

        // Bottom-right convex rounded corner.
        path.addCurve(
            to: CGPoint(x: right, y: rect.maxY - bottomRadius),
            control1: CGPoint(x: right - bottomRadius + bottom, y: rect.maxY),
            control2: CGPoint(x: right, y: rect.maxY - bottomRadius + bottom)
        )

        path.addLine(to: CGPoint(x: right, y: rect.minY + topRadius))

        // Top-right flare, mirrored.
        path.addCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control1: CGPoint(x: right, y: rect.minY + topRadius - top),
            control2: CGPoint(x: rect.maxX - top, y: rect.minY)
        )

        path.closeSubpath()
        return path
    }
}
