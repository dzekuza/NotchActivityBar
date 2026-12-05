import AppKit
import SwiftUI

enum NotchyMood: Equatable {
    case idle
    case hoverLooking
    case asleep
    case agentWaiting
    case recording
}

/// Notch companion: a pair of glowing eyes that follow the pointer and blink,
/// close after 2 minutes of inactivity, and hop when a Claude agent waits for
/// permission.
struct NotchyCompanionView: View {
    let mood: NotchyMood
    let anchor: CGPoint

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: reduceMotion)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let gaze = gazeOffset()

            ZStack {
                HStack(spacing: Theme.Eyes.spacing) {
                    eye(at: t)
                    eye(at: t)
                }
                .offset(x: gaze.width, y: gaze.height + hopOffset(at: t))

                if mood == .asleep && !reduceMotion {
                    FloatingZView(time: t)
                        .offset(x: 26, y: 3)
                }
            }
            .frame(height: Theme.companionHeight)
        }
        .accessibilityHidden(true)
    }

    private func eye(at time: TimeInterval) -> some View {
        Ellipse()
            .fill(Theme.Eyes.fill)
            .frame(width: Theme.Eyes.width, height: Theme.Eyes.height)
            .scaleEffect(x: 1, y: openness(at: time))
            .shadow(color: Theme.Eyes.innerGlow, radius: 3)
            .shadow(color: Theme.Eyes.outerGlow, radius: 7)
    }

    /// 1 is wide open; a quick dip every few seconds is the blink.
    private func openness(at time: TimeInterval) -> CGFloat {
        if mood == .asleep {
            return reduceMotion ? 0.14 : CGFloat(0.14 + 0.03 * sin(time * .pi / 1.6))
        }
        guard !reduceMotion else { return 1 }
        let blinkLength = 0.18
        let phase = time.truncatingRemainder(dividingBy: 4.2)
        guard phase < blinkLength else { return 1 }
        return CGFloat(1 - 0.9 * sin(phase / blinkLength * .pi))
    }

    private func gazeOffset() -> CGSize {
        guard !reduceMotion, mood != .asleep else { return .zero }
        return Self.gaze(from: anchor, to: NSEvent.mouseLocation)
    }

    /// How far the eyes shift to watch `pointer`, in SwiftUI's y-down space.
    /// Both points are in AppKit screen coordinates (y-up).
    static func gaze(from anchor: CGPoint, to pointer: CGPoint) -> CGSize {
        let range = Theme.Eyes.gazeRange
        let falloff = Theme.Eyes.gazeFalloff
        return CGSize(
            width: tanh((pointer.x - anchor.x) / falloff) * range.width,
            height: tanh((anchor.y - pointer.y) / falloff) * range.height
        )
    }

    private func hopOffset(at time: TimeInterval) -> CGFloat {
        guard mood == .agentWaiting, !reduceMotion else { return 0 }
        let phase = time.truncatingRemainder(dividingBy: 1.1) / 1.1
        guard phase < 0.7 else { return 0 }
        return CGFloat(-3 * sin(phase / 0.7 * .pi))
    }
}

private struct FloatingZView: View {
    let time: TimeInterval

    var body: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { index in
                let offsetPhase = (time + Double(index) * 1.2).truncatingRemainder(dividingBy: 3.6) / 3.6
                let opacity = offsetPhase < 0.2 ? (offsetPhase / 0.2) : max(0, 1.0 - (offsetPhase - 0.2) / 0.8)
                Text("z")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Theme.Eyes.innerGlow)
                    .opacity(opacity)
                    .offset(
                        x: CGFloat(offsetPhase * 8.0),
                        y: CGFloat(-offsetPhase * 14.0)
                    )
            }
        }
    }
}
