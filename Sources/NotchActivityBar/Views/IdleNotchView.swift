import SwiftUI

/// Accessory pills rendered below the idle notch (toast or agent permission).
struct IdleAccessoryPillsView: View {
    var pillHeight: CGFloat = Theme.idleHeight
    var toast: NotchToast?
    var pendingAgent: ClaudeOwnedAgent?
    var onRespondAgentPermission: (ClaudeOwnedAgent, Bool) -> Void = { _, _ in }

    var body: some View {
        ZStack(alignment: .top) {
            if toast == nil, let pendingAgent, let permission = pendingAgent.pendingPermission {
                agentPermissionPill(agent: pendingAgent, toolName: permission.toolName)
                    .padding(.top, pillHeight + Theme.toastGap)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            if let toast {
                toastPill(toast)
                    .padding(.top, pillHeight + Theme.toastGap)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private func agentPermissionPill(agent: ClaudeOwnedAgent, toolName: String) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(Theme.info)
                .frame(width: 7, height: 7)
            Text("\(agent.projectName) wants to run \(toolName)")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.primaryText)
                .lineLimit(1)
                .truncationMode(.middle)

            Spacer(minLength: 6)

            Button("Decline") { onRespondAgentPermission(agent, false) }
                .buttonStyle(PillButtonStyle())
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.secondaryText)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(Theme.inactiveTabBackground))

            Button("Accept") { onRespondAgentPermission(agent, true) }
                .buttonStyle(PillButtonStyle())
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.activeTabText)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(Theme.activeTabBackground))
        }
        .padding(.horizontal, 12)
        .frame(width: Theme.recordingPillWidth, height: Theme.accessoryPillHeight)
        .glassPill()
    }

    private func toastPill(_ toast: NotchToast) -> some View {
        HStack(spacing: 6) {
            Image(systemName: toast.systemImage)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.amber)
            Text(toast.title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.primaryText)
                .lineLimit(1)
        }
        .padding(.horizontal, 14)
        .frame(height: Theme.toastPillHeight)
        .glassPill()
    }
}

/// The pill's counterpart to `TranscribingIndicatorView`: same pulsing dots,
/// tuned for white-on-gradient rather than the panel's palette.
struct PillListeningIndicator: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isAnimating = false

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(Theme.onMedia)
                    .frame(width: 4, height: 4)
                    .opacity(isAnimating ? 1 : 0.25)
                    .animation(
                        reduceMotion ? nil : .easeInOut(duration: 0.6)
                            .repeatForever(autoreverses: true)
                            .delay(Double(index) * 0.15),
                        value: isAnimating
                    )
            }
            Text("Listening…")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.onMedia)
                .shadow(color: Theme.mediaScrim.opacity(0.35), radius: 2, y: 1)
        }
        .onAppear { isAnimating = true }
    }
}

struct PulsingRecordDot: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dimmed = false

    var body: some View {
        Circle()
            .fill(Theme.danger)
            .frame(width: 7, height: 7)
            .shadow(color: Theme.danger.opacity(0.7), radius: 3)
            .opacity(dimmed ? 0.35 : 1)
            .animation(
                reduceMotion ? nil : .easeInOut(duration: 0.8).repeatForever(autoreverses: true),
                value: dimmed
            )
            .onAppear { dimmed = true }
    }
}
