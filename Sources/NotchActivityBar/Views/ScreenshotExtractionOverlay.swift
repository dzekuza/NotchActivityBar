import AppKit
import SwiftUI

struct ScreenshotExtractionOverlay: View {
    let item: ScreenshotItem
    let state: ScreenshotExtractionState?
    let hasAPIKey: Bool
    let onClose: () -> Void
    let onRetry: () -> Void

    var body: some View {
        PanelModalContainer(onClose: onClose) {
            Image(systemName: "text.viewfinder")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.secondaryText)
            Text(item.appName)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Theme.tertiaryText)
        } headerTrailing: {
            ModalHeaderIconButton(systemImage: "xmark", accessibilityLabel: "Close", action: onClose)
        } content: {
            bodyContent
                .frame(maxHeight: min(Theme.expandedMaxHeight - 80, 320))
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
        }
    }

    @ViewBuilder
    private var bodyContent: some View {
        if !hasAPIKey {
            Text("Add a Gemini API key in Settings to extract text from screenshots.")
                .font(.system(size: 12))
                .foregroundStyle(Theme.secondaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            switch state {
            case nil, .loading:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Extracting text…")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

            case .success(let text, let links):
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(text)
                            .font(Theme.Typography.modalBody)
                            .foregroundStyle(Theme.primaryText)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        if !links.isEmpty {
                            Divider()
                            Text("Links")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Theme.secondaryText)
                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(links, id: \.self) { link in
                                    Button {
                                        NSWorkspace.shared.open(link)
                                    } label: {
                                        Text(link.absoluteString)
                                            .font(.system(size: 11))
                                            .foregroundStyle(Theme.primaryText)
                                            .underline()
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }

            case .failure(let message):
                VStack(alignment: .leading, spacing: 8) {
                    Text(message)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.danger)
                    Button("Retry", action: onRetry)
                        .buttonStyle(PillButtonStyle())
                        .font(Theme.Typography.pillLabel)
                        .foregroundStyle(Theme.primaryText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Theme.inactiveTabBackground))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}
