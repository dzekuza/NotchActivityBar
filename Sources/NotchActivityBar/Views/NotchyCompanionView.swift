import SwiftUI

enum NotchyMood: Equatable {
    case walking
    case hoverLooking
    case asleep
    case agentWaiting
    case recording
}

/// Animated notch companion ("Notchy") based on the Companion design spec.
/// Walks back and forth inside the idle notch, looks toward the pointer on hover,
/// sleeps after 2 minutes of inactivity, hops/cheers when a Claude agent waits
/// for permission, and stands still while recording.
struct NotchyCompanionView: View {
    let mood: NotchyMood
    let trackWidth: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion || mood == .recording)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let walkProgress = walkPhase(at: t)
            let isWalking = mood == .walking && !reduceMotion
            let xOffset = isWalking ? walkProgress * max(trackWidth - 26, 0) : 0
            let facingLeft = isWalking && isReturning(at: t)

            ZStack(alignment: .topLeading) {
                NotchyCharacter(mood: mood, time: reduceMotion ? 0 : t, reduceMotion: reduceMotion)
                    .scaleEffect(x: facingLeft ? -1 : 1, y: 1)
                    .offset(x: xOffset, y: 0)

                if mood == .asleep && !reduceMotion {
                    FloatingZView(time: t)
                        .offset(x: 24, y: -2)
                }
            }
            .frame(width: trackWidth, height: Theme.companionHeight, alignment: .leading)
        }
    }

    /// Smooth ease-in-out ping-pong over a 12-second cycle (6s out, 6s back).
    private func walkPhase(at time: TimeInterval) -> CGFloat {
        let cycle = time.truncatingRemainder(dividingBy: 12.0)
        let raw = cycle < 6.0 ? (cycle / 6.0) : (1.0 - (cycle - 6.0) / 6.0)
        // Ease-in-out curve
        return CGFloat(raw * raw * (3.0 - 2.0 * raw))
    }

    private func isReturning(at time: TimeInterval) -> Bool {
        time.truncatingRemainder(dividingBy: 12.0) >= 6.0
    }
}

private struct NotchyCharacter: View {
    let mood: NotchyMood
    let time: TimeInterval
    let reduceMotion: Bool

    private var swingAngle: Double {
        guard mood == .walking, !reduceMotion else { return 0 }
        return sin(time * .pi * 2.0) * 26.0
    }

    private var bodyBob: CGFloat {
        guard mood == .walking, !reduceMotion else { return 0 }
        return CGFloat((sin(time * .pi * 4.0) + 1.0) * -0.4)
    }

    private var hopY: CGFloat {
        guard mood == .agentWaiting, !reduceMotion else { return 0 }
        let phase = time.truncatingRemainder(dividingBy: 1.1) / 1.1
        if phase < 0.35 {
            let p = phase / 0.35
            return CGFloat(-4.0 * sin(p * .pi / 2.0))
        } else if phase < 0.70 {
            let p = (phase - 0.35) / 0.35
            return CGFloat(-4.0 * cos(p * .pi / 2.0))
        }
        return 0
    }

    private var breatheScaleY: CGFloat {
        guard mood == .asleep, !reduceMotion else { return 1.0 }
        return CGFloat(0.995 + 0.025 * sin(time * .pi / 1.6))
    }

    private var blinkScaleY: CGFloat {
        if mood == .asleep { return 0.12 }
        guard !reduceMotion else { return 1.0 }
        let cycle = time.truncatingRemainder(dividingBy: 5.0)
        if cycle > 4.7 && cycle < 4.9 {
            return 0.1
        }
        return 1.0
    }

    private var eyeLookX: CGFloat {
        guard mood == .hoverLooking, !reduceMotion else { return 0 }
        return CGFloat(sin(time * .pi / 1.5) * 1.5)
    }

    private let limbSecondary = Color(red: 0.631, green: 0.631, blue: 0.651)
    private let limbPrimary = Color(red: 0.780, green: 0.780, blue: 0.800)

    var body: some View {
        ZStack {
            // Back arm (a2)
            RoundedRectangle(cornerRadius: 1.5)
                .fill(limbSecondary)
                .frame(width: 3, height: 7)
                .offset(x: -9.5, y: 1.5)
                .rotationEffect(
                    .degrees(mood == .agentWaiting ? 150 : -swingAngle),
                    anchor: .top
                )

            // Back leg (l2)
            legView(color: limbSecondary)
                .offset(x: 3, y: 7)
                .rotationEffect(.degrees(-swingAngle), anchor: .top)

            // Front leg (l1)
            legView(color: limbPrimary)
                .offset(x: -3, y: 7)
                .rotationEffect(.degrees(swingAngle), anchor: .top)

            // Body + head notch + eyes
            ZStack {
                RoundedRectangle(cornerRadius: 7)
                    .fill(Theme.primaryText)
                    .frame(width: 16, height: 16)

                // Hardware notch cutout on Notchy's head
                UnevenRoundedRectangle(
                    topLeadingRadius: 0,
                    bottomLeadingRadius: 1.5,
                    bottomTrailingRadius: 1.5,
                    topTrailingRadius: 0
                )
                .fill(Theme.panelBackground)
                .frame(width: 6, height: 3.5)
                .offset(y: -6.25)

                // Eyes
                HStack(spacing: 2.5) {
                    Circle()
                        .fill(Theme.panelBackground)
                        .frame(width: 3, height: 3)
                    Circle()
                        .fill(Theme.panelBackground)
                        .frame(width: 3, height: 3)
                }
                .scaleEffect(x: 1, y: blinkScaleY)
                .offset(x: 1.2 + eyeLookX, y: 1.5)
            }
            .offset(y: -2.5 + bodyBob)

            // Front arm (a1)
            RoundedRectangle(cornerRadius: 1.5)
                .fill(limbPrimary)
                .frame(width: 3, height: 7)
                .offset(x: 9.5, y: 1.5)
                .rotationEffect(
                    .degrees(mood == .agentWaiting ? -150 : swingAngle),
                    anchor: .top
                )
        }
        .frame(width: 24, height: 28)
        .scaleEffect(x: 1, y: breatheScaleY, anchor: .bottom)
        .offset(y: hopY)
    }

    private func legView(color: Color) -> some View {
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 2)
                .fill(color)
                .frame(width: 4, height: 8)
            RoundedRectangle(cornerRadius: 1.5)
                .fill(color)
                .frame(width: 6, height: 3)
        }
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
                    .foregroundStyle(Color(red: 0.541, green: 0.541, blue: 0.565))
                    .opacity(opacity)
                    .offset(
                        x: CGFloat(offsetPhase * 8.0),
                        y: CGFloat(-offsetPhase * 16.0)
                    )
            }
        }
    }
}
