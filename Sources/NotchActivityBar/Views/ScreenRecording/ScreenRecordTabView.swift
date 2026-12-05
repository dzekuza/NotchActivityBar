import SwiftUI

struct ScreenRecordTabView: View {
    @Bindable var controller: ScreenRecordingController
    let searchText: String
    /// Starting needs the panel out of the way of the system picker.
    let onRecord: (ScreenRecordingTarget) -> Void

    private var recordings: [ScreenRecording] {
        guard !searchText.isEmpty else { return controller.recordings }
        return controller.recordings.filter { $0.url.lastPathComponent.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if ScreenRecordingController.isSupported {
                ScreenRecordControls(controller: controller, onRecord: onRecord)
                    .padding(.horizontal, 20)
                if let error = controller.lastError {
                    Text(error)
                        .font(Theme.Typography.sectionSubtitle)
                        .foregroundStyle(Theme.danger)
                        .lineLimit(2)
                        .padding(.horizontal, 20)
                }
                HorizontalCardShelf(
                    items: recordings,
                    emptySystemImage: searchText.isEmpty ? "record.circle" : "magnifyingglass",
                    emptyTitle: searchText.isEmpty ? "No screen recordings yet" : "No matches",
                    emptySubtitle: searchText.isEmpty ? "Saved to Movies › Notch Recordings" : "Try a different search"
                ) { recording in
                    ScreenRecordingCardView(recording: recording) {
                        controller.moveToTrash(recording)
                    }
                }
            } else {
                EmptyStateView(
                    systemImage: "record.circle",
                    title: "Screen recording needs macOS 15",
                    subtitle: "Update macOS to use it"
                )
                .frame(width: Theme.expandedWidth, height: Theme.cardShelfHeight)
            }
        }
        // Picks up files renamed or removed in Finder.
        .onAppear { controller.reload() }
    }
}
