import Foundation
@preconcurrency import ScreenCaptureKit

/// Wraps the system's screen/window picker, which highlights what is about to
/// be captured.
@MainActor
final class ScreenSharePicker: NSObject, SCContentSharingPickerObserver {
    private var completion: ((Result<SCContentFilter?, Error>) -> Void)?

    /// Calls back with `nil` if the user cancels.
    func pick(_ target: ScreenRecordingTarget, completion: @escaping (Result<SCContentFilter?, Error>) -> Void) {
        self.completion = completion

        var configuration = SCContentSharingPickerConfiguration()
        configuration.allowedPickerModes = target == .screen ? .singleDisplay : .singleWindow
        configuration.excludedBundleIDs = [Bundle.main.bundleIdentifier].compactMap { $0 }

        let picker = SCContentSharingPicker.shared
        picker.defaultConfiguration = configuration
        picker.maximumStreamCount = 1
        picker.add(self)
        picker.isActive = true
        picker.present(using: target == .screen ? .display : .window)
    }

    private func finish(_ result: Result<SCContentFilter?, Error>) {
        let picker = SCContentSharingPicker.shared
        picker.remove(self)
        picker.isActive = false
        let completion = completion
        self.completion = nil
        completion?(result)
    }

    nonisolated func contentSharingPicker(_ picker: SCContentSharingPicker, didUpdateWith filter: SCContentFilter, for stream: SCStream?) {
        Task { @MainActor in self.finish(.success(filter)) }
    }

    nonisolated func contentSharingPicker(_ picker: SCContentSharingPicker, didCancelFor stream: SCStream?) {
        Task { @MainActor in self.finish(.success(nil)) }
    }

    nonisolated func contentSharingPickerStartDidFailWithError(_ error: any Error) {
        Task { @MainActor in self.finish(.failure(error)) }
    }
}
