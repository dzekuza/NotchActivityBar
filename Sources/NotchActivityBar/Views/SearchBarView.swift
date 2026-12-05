import AppKit
import SwiftUI

struct SearchBarView: View {
    @Binding var text: String
    let activeTab: AppTab
    let onClearAll: () -> Void
    let onCheckForUpdates: () -> Void
    var isPrivacyMuted: Bool = false
    var cameraAccessDenied: Bool = false
    var isRecording: Bool = false
    var onToggleRecording: () -> Void = {}
    var onTogglePrivacyMute: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var isSearchFocused: Bool

    private var canClearActiveTab: Bool {
        activeTab == .clipboard || activeTab == .notes || activeTab == .compress
    }

    private var clearAllTitle: String {
        switch activeTab {
        case .clipboard: "Clear Clipboard"
        case .notes: "Clear Notes"
        case .compress: "Clear Compressed List"
        default: "Clear All"
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.tertiaryText)
                TextField("Search", text: $text, prompt: Theme.prompt("Search"))
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.primaryText)
                    .focused($isSearchFocused)

                if !text.isEmpty {
                    Button {
                        text = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.tertiaryText)
                    }
                    .buttonStyle(IconCircleButtonStyle())
                    .help("Clear search")
                    .accessibilityLabel("Clear search")
                    .transition(.opacity)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(
                Theme.cardBackground,
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(isSearchFocused ? Theme.cardBorderHover : Theme.cardBorderDefault, lineWidth: 1)
            }
            .animation(Theme.Motion.springInteractive(reduceMotion: reduceMotion), value: text.isEmpty)
            .animation(Theme.Motion.springInteractive(reduceMotion: reduceMotion), value: isSearchFocused)

            Button(action: onToggleRecording) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Theme.danger)
                        .frame(width: 7, height: 7)
                    Text(isRecording ? "Stop" : "Record")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(isRecording ? Theme.activeTabText : Theme.primaryText)
                }
                .padding(.horizontal, 12)
                .frame(height: 32)
                .background(
                    isRecording ? Theme.danger : Theme.inactiveTabBackground,
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
            }
            .buttonStyle(PillButtonStyle())
            .help(isRecording ? "Stop Recording" : "Start Live Recording")

            Button(action: onTogglePrivacyMute) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(isPrivacyMuted || cameraAccessDenied ? Theme.danger : Theme.success)
                        .frame(width: 7, height: 7)
                    Text(isPrivacyMuted ? "Muted" : "Mic & cam on")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(isPrivacyMuted ? Theme.danger : Theme.primaryText)
                }
                .padding(.horizontal, 10)
                .frame(height: 32)
                .background(
                    isPrivacyMuted ? Theme.danger.opacity(0.15) : Theme.inactiveTabBackground,
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
            }
            .buttonStyle(PillButtonStyle())
            .help(
                cameraAccessDenied
                    ? "Camera access denied — enable it in System Settings > Privacy & Security > Camera"
                    : (isPrivacyMuted ? "Unmute Microphone & Camera" : "Mute Microphone & Camera")
            )

            Menu {
                if canClearActiveTab {
                    Button(clearAllTitle, role: .destructive, action: onClearAll)
                    Divider()
                }
                Button("Check for Updates…", action: onCheckForUpdates)
                Divider()
                Button("Quit Notch Activity Bar") {
                    NSApp.terminate(nil)
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.secondaryText)
                    .frame(width: 32, height: 32)
                    .background(
                        Theme.inactiveTabBackground,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .buttonStyle(IconCircleButtonStyle())
            .help("More: Clear all, Check for updates, Quit")
            .accessibilityLabel("More actions")
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 10)
    }
}
