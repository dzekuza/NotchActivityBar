import SwiftUI

/// The language chooser shown under the notch as a recording begins.
struct LanguagePrompt: Equatable {
    var languages: [MeetingLanguage]
    var selectedCode: String
    var engineSupportsSelection: Bool

    static func == (lhs: LanguagePrompt, rhs: LanguagePrompt) -> Bool {
        lhs.selectedCode == rhs.selectedCode
            && lhs.engineSupportsSelection == rhs.engineSupportsSelection
            && lhs.languages == rhs.languages
    }
}

/// Accessory pills rendered below the idle notch (toast, language chooser, or live recording banner).
struct IdleAccessoryPillsView: View {
    var pillHeight: CGFloat = Theme.idleHeight
    var toast: NotchToast?
    var isRecording: Bool = false
    var liveTranscript: String = ""
    var onStopRecording: () -> Void = {}
    var languagePrompt: LanguagePrompt?
    var onSelectLanguage: (String) -> Void = { _ in }
    var onConfirmLanguage: () -> Void = {}
    var pendingAgent: ClaudeOwnedAgent?
    var onRespondAgentPermission: (ClaudeOwnedAgent, Bool) -> Void = { _, _ in }

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack(alignment: .top) {
            // The language prompt outranks the recording banner: it is only up
            // for the opening seconds, and it is the one thing the user may
            // need to act on before the meeting is lost to the wrong language.
            if toast == nil, let languagePrompt {
                languagePill(languagePrompt)
                    .padding(.top, pillHeight + Theme.toastGap)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            } else if toast == nil, isRecording {
                recordingPill
                    .padding(.top, pillHeight + Theme.toastGap)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            } else if toast == nil, let pendingAgent, let permission = pendingAgent.pendingPermission {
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
                .fill(Color(red: 0.353, green: 0.635, blue: 1.0))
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
        .frame(width: Theme.recordingPillWidth, height: Theme.languagePillHeight)
        .background {
            if reduceTransparency {
                Capsule().fill(Theme.panelBackground)
            } else {
                Capsule()
                    .fill(.ultraThinMaterial)
                    .overlay(Capsule().fill(Theme.panelTranslucentTint))
            }
        }
        .overlay {
            Capsule().stroke(Theme.panelBorder, lineWidth: 1)
        }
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
        .background {
            if reduceTransparency {
                Capsule().fill(Theme.panelBackground)
            } else {
                Capsule()
                    .fill(.ultraThinMaterial)
                    .overlay(Capsule().fill(Theme.panelTranslucentTint))
            }
        }
        .overlay {
            Capsule().stroke(Theme.panelBorder, lineWidth: 1)
        }
    }

    private func languagePill(_ prompt: LanguagePrompt) -> some View {
        HStack(spacing: 8) {
            PulsingRecordDot()
            Text("Language")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.9))

            Menu {
                ForEach(prompt.languages) { language in
                    Button(language.displayName) { onSelectLanguage(language.code) }
                }
            } label: {
                HStack(spacing: 3) {
                    Text(MeetingLanguageCatalog.displayName(for: prompt.selectedCode))
                        .font(.system(size: 11, weight: .semibold))
                        .lineLimit(1)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 8, weight: .bold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.black.opacity(0.28)))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()

            if !prompt.engineSupportsSelection {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white)
                    .help("Apple Speech can't transcribe this language — switch to Gemini Live in Settings.")
            }

            Spacer(minLength: 0)

            Button(action: onConfirmLanguage) {
                Text("OK")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.black.opacity(0.28)))
            }
            .buttonStyle(PillButtonStyle())
        }
        .padding(.horizontal, 12)
        .frame(width: Theme.languagePromptWidth, height: Theme.languagePillHeight)
        .background(SiriGradientView().clipShape(Capsule()))
    }

    private var recordingPill: some View {
        HStack(spacing: 8) {
            PulsingRecordDot()
            LiveTranscriptTicker(text: liveTranscript)

            Button(action: onStopRecording) {
                Text("Stop")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.black.opacity(0.28)))
            }
            .buttonStyle(PillButtonStyle())
        }
        .padding(.horizontal, 12)
        .frame(width: Theme.recordingPillWidth, height: Theme.recordingPillHeight)
        .background(SiriGradientView().clipShape(Capsule()))
    }
}

/// The live transcript as a one-line ticker that keeps the newest words in
/// view, sliding older text off to the left.
///
/// Truncating with an ellipsis showed the *oldest* words and hid everything
/// being said, which is backwards for a live transcript — so this pins the
/// scroll to the trailing edge instead. Only the tail of the transcript is
/// rendered: by the end of a long meeting the full string is many thousands of
/// characters, and laying all of it out twice a second to look at the last few
/// words is wasted work.
private struct LiveTranscriptTicker: View {
    let text: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let tailCharacterLimit = 220
    private static let tailID = "transcript-tail"

    private var trimmedText: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var displayText: String {
        let trimmed = trimmedText
        guard trimmed.count > Self.tailCharacterLimit else { return trimmed }
        return String(trimmed.suffix(Self.tailCharacterLimit))
    }

    var body: some View {
        // Before the first words land there is nothing to ticker, and a static
        // "Recording…" made a live pill look frozen — the pulsing dots say the
        // recogniser is listening rather than stuck.
        if trimmedText.isEmpty {
            PillListeningIndicator()
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            ticker
        }
    }

    private var ticker: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    Text(displayText)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        // Recognised words land in bursts, and re-rendering the
                        // string outright made them pop in. Cross-fading the
                        // change lets the new tail arrive with the scroll that
                        // brings it into view instead of ahead of it.
                        .contentTransition(.opacity)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: displayText)
                    // Anchor to scroll to; scrolling to the text itself would
                    // align its leading edge and show the start, not the end.
                    Color.clear
                        .frame(width: 1, height: 1)
                        .id(Self.tailID)
                }
            }
            .scrollDisabled(true)
            .onChange(of: displayText, initial: true) { _, _ in
                guard !reduceMotion else {
                    proxy.scrollTo(Self.tailID, anchor: .trailing)
                    return
                }
                withAnimation(.easeOut(duration: 0.25)) {
                    proxy.scrollTo(Self.tailID, anchor: .trailing)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Fades text out as it leaves rather than clipping it mid-glyph.
        .mask(
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black, location: 0.08),
                    .init(color: .black, location: 1),
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        )
    }
}

/// The pill's counterpart to `TranscribingIndicatorView`: same pulsing dots,
/// tuned for white-on-gradient rather than the panel's palette.
private struct PillListeningIndicator: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isAnimating = false

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(.white)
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
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
        }
        .onAppear { isAnimating = true }
    }
}

/// A continuously flowing, Apple-Intelligence-style multicolor gradient used
/// as the recording extension's background. Two back-to-back copies of the
/// same color sequence are translated by exactly one tile width per loop, so
/// the wraparound is seamless.
private struct SiriGradientView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scrolled = false

    private let baseColors: [Color] = [
        Color(red: 0.36, green: 0.34, blue: 1.0),
        Color(red: 0.68, green: 0.32, blue: 1.0),
        Color(red: 1.0, green: 0.36, blue: 0.66),
        Color(red: 1.0, green: 0.56, blue: 0.26)
    ]

    var body: some View {
        GeometryReader { proxy in
            let tileWidth = max(proxy.size.width, 1)
            LinearGradient(colors: baseColors + baseColors, startPoint: .leading, endPoint: .trailing)
                .frame(width: tileWidth * 2, height: proxy.size.height)
                .offset(x: scrolled ? -tileWidth : 0)
                .onAppear {
                    guard !reduceMotion else { return }
                    withAnimation(.linear(duration: 2.4).repeatForever(autoreverses: false)) {
                        scrolled = true
                    }
                }
        }
        .clipped()
    }
}

private struct PulsingRecordDot: View {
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
